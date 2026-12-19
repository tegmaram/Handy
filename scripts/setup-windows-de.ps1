# Applies the "Handy Minimal" profile to a local Handy installation (Windows).
# Downloads the recommended multilingual model into Handy's model folder and
# updates %APPDATA%\com.pais.handy\settings_store.json (backup written first).
param(
    [string]$ModelId = "cohere-transcribe-2.0",
    [string]$StorePath = (Join-Path $env:APPDATA "com.pais.handy\settings_store.json"),
    [string]$ModelsDir = (Join-Path $env:APPDATA "com.pais.handy\models"),
    [switch]$SkipModelDownload,
    [switch]$SkipSettings
)

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path -Parent $PSScriptRoot
$catalogPath = Join-Path $repoRoot "src-tauri\src\catalog\catalog.json"

if (-not (Test-Path $catalogPath)) {
    throw "Catalog not found at $catalogPath"
}

$catalog = Get-Content $catalogPath -Raw | ConvertFrom-Json
$model = $catalog.models | Where-Object { $_.id -eq $ModelId -and $_.role -eq "asr" } | Select-Object -First 1
if (-not $model) {
    throw "Unknown ASR model id '$ModelId'. Check src-tauri\src\catalog\catalog.json."
}

$quant = $model.quant
$file = $model.files.PSObject.Properties[$quant].Value
$filename = $file.filename
$selectedModel = "$($model.repository)/$filename"
$url = "https://huggingface.co/$($model.repository)/resolve/$($model.revision)/$filename"
$expectedSha = $file.sha256
$target = Join-Path $ModelsDir $filename

Write-Host "Model:    $($model.name) ($ModelId, $quant)"
Write-Host "File:     $filename ($([Math]::Round($file.size / 1MB)) MB)"
Write-Host "Selected: $selectedModel"

if (-not $SkipModelDownload) {
    New-Item -ItemType Directory -Force -Path $ModelsDir | Out-Null

    $needDownload = $true
    if (Test-Path $target) {
        $existingHash = (Get-FileHash -Algorithm SHA256 -Path $target).Hash.ToLowerInvariant()
        if ($existingHash -eq $expectedSha) {
            Write-Host "Model already present and verified."
            $needDownload = $false
        }
        else {
            Write-Warning "Existing $filename has a wrong SHA-256; re-downloading."
            Remove-Item -Force $target
        }
    }

    if ($needDownload) {
        $partial = "$target.partial"
        Write-Host "Downloading to $partial ..."
        & curl.exe -L --fail --retry 5 --retry-delay 3 -C - -o $partial $url
        if ($LASTEXITCODE -ne 0) {
            throw "curl failed with exit code $LASTEXITCODE"
        }
        $actualHash = (Get-FileHash -Algorithm SHA256 -Path $partial).Hash.ToLowerInvariant()
        if ($actualHash -ne $expectedSha) {
            throw "SHA-256 mismatch for ${filename}: got $actualHash, expected $expectedSha"
        }
        Move-Item -Force $partial $target
        Write-Host "Download verified and moved into place."
    }
}

if (-not $SkipSettings) {
    $storeDir = Split-Path -Parent $StorePath
    New-Item -ItemType Directory -Force -Path $storeDir | Out-Null

    if (Test-Path $StorePath) {
        $backup = "$StorePath.bak"
        if (-not (Test-Path $backup)) {
            Copy-Item -Force $StorePath $backup
            Write-Host "Backed up settings to $backup"
        }
        $store = Get-Content $StorePath -Raw | ConvertFrom-Json
    }
    else {
        $store = [pscustomobject]@{ settings = [pscustomobject]@{} }
    }

    if (-not $store.PSObject.Properties["settings"]) {
        $store | Add-Member -NotePropertyName settings -NotePropertyValue ([pscustomobject]@{})
    }
    $s = $store.settings
    if (-not $s) {
        $s = [pscustomobject]@{}
        $store.settings = $s
    }

    $values = [ordered]@{
        selected_model          = $selectedModel
        selected_language       = "auto"
        spoken_languages        = @("de", "en")
        vad_enabled             = $true
        overlay_style           = "minimal"
        audio_feedback          = $true
        audio_feedback_volume   = 0.4
        start_hidden            = $true
        autostart_enabled       = $true
        history_limit           = 25
        log_level               = "info"
    }

    foreach ($key in $values.Keys) {
        if ($s.PSObject.Properties[$key]) {
            $s.$key = $values[$key]
        }
        else {
            $s | Add-Member -NotePropertyName $key -NotePropertyValue $values[$key]
        }
    }

    # Keep the legacy shortcut bool in sync for older builds that read it.
    if ($s.PSObject.Properties["push_to_talk"]) {
        $s.push_to_talk = $true
    }
    else {
        $s | Add-Member -NotePropertyName push_to_talk -NotePropertyValue $true
    }

    $store | ConvertTo-Json -Depth 64 | Set-Content -Path $StorePath -Encoding UTF8
    Write-Host "Settings updated: $StorePath"
}

Write-Host "Done. Start Handy; it will register autostart, live in the tray and use $($model.name)."
