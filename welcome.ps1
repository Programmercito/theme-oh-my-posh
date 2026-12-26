[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$pc = $env:COMPUTERNAME
$user = $env:USERNAME

# Dashboard configuration
$WeatherConfig = @{
    Enabled = $true
    City = "La Paz"
    Latitude = -16.4897
    Longitude = -68.1193
    Units = "celsius"
}
$weatherLocation = "$($WeatherConfig.City)|$($WeatherConfig.Latitude)|$($WeatherConfig.Longitude)|$($WeatherConfig.Units)"

# Icons
$i_user   = [char]0xf007
$i_ram    = [char]0xf2db
$i_node   = [char]0xe718
$i_java   = [char]0xe738
$i_php    = [char]0xe73d
$i_go     = [char]0xe626
$i_rust   = [char]0xe7a8
$i_news   = [char]0xf1ea
$i_link   = [char]0xf0c1 # 
$i_clock  = [char]0xf017
$i_weather = [char]0xf0c2

# Box & Special characters
$c_hz  = [char]0x2500 # ─
$c_vr  = [char]0x2502 # │
$c_fb  = [char]0x2588 # █
$c_ls  = [char]0x2591 # ░
$c_dot = [char]0x2022 # •
$c_ul  = [char]0x250c # ┌
$c_ll  = [char]0x2514 # └

function Get-WeatherData {
    param($Config)

    $fallback = @{
        City = $Config.City
        Temperature = "N/A"
        Description = "Sin datos"
        WeatherCode = -1
    }

    if (-not $Config.Enabled) {
        return $fallback
    }

    try {
        $latitude = $Config.Latitude.ToString([Globalization.CultureInfo]::InvariantCulture)
        $longitude = $Config.Longitude.ToString([Globalization.CultureInfo]::InvariantCulture)
        $unitQuery = if ($Config.Units -eq "fahrenheit") { "fahrenheit" } else { "celsius" }
        $weatherUrl = "https://api.open-meteo.com/v1/forecast?latitude=$latitude&longitude=$longitude&current=temperature_2m,weather_code,is_day&temperature_unit=$unitQuery&timezone=auto"
        $response = Invoke-RestMethod -Uri $weatherUrl -TimeoutSec 5
        $description = switch ([int]$response.current.weather_code) {
            0 { "Despejado" }
            { $_ -in 1, 2 } { "Parcialmente nublado" }
            3 { "Nublado" }
            { $_ -in 45, 48 } { "Neblina" }
            { $_ -in 51, 53, 55, 56, 57 } { "Llovizna" }
            { $_ -in 61, 63, 65, 66, 67, 80, 81, 82 } { "Lluvia" }
            { $_ -in 71, 73, 75, 77, 85, 86 } { "Nieve" }
            { $_ -in 95, 96, 99 } { "Tormenta" }
            default { "Clima variable" }
        }
        return @{
            City = $Config.City
            Temperature = [math]::Round([double]$response.current.temperature_2m)
            Description = $description
            WeatherCode = [int]$response.current.weather_code
        }
    } catch {
        return $fallback
    }
}

# Cache System
$cacheFile = "$env:TEMP\devcito_cache.json"
$cache = $null
$needsUpdate = $true

if (Test-Path $cacheFile) {
    try {
        $cache = Get-Content $cacheFile -Raw -ErrorAction SilentlyContinue | ConvertFrom-Json
        if ($cache -and $cache.timestamp -and (New-TimeSpan -Start (Get-Date $cache.timestamp) -End (Get-Date)).TotalHours -lt 1) {
            $needsUpdate = $false
        }
    } catch {}
}

if ($cache -and
    $cache.articles -and
    $cache.articles.Count -gt 0 -and
    $cache.PSObject.Properties.Name -contains "rust" -and
    $cache.PSObject.Properties.Name -contains "weather" -and
    $cache.weatherLocation -eq $weatherLocation) {
    $v_node = $cache.node
    $v_java = $cache.java
    $v_php  = $cache.php
    $v_go   = $cache.go
    $v_rust = $cache.rust
    $weather = $cache.weather
    # Select a random article from the cached list on the fly!
    $article = $cache.articles | Get-Random
    $newsTitle = $article.title
    $newsUrl = $article.url
} else {
    # Synchronous first-time fetch to populate cache
    function Get-Ver-Sync ($cmd, $arg) {
        try {
            if (Get-Command $cmd -ErrorAction SilentlyContinue) {
                $out = & $cmd $arg 2>&1 | Out-String
                if ($out -match '"([^"]+)"\s+(.*LTS.*)') { return "$($matches[1]) $($matches[2])".Trim() }
                elseif ($out -match '(\d+\.\d+\.\d+)') { return $matches[0] }
                elseif ($out -match '(\d+\.\d+)') { return $matches[0] }
                elseif ($out -match '(\d+)') { return $matches[0] }
            }
        } catch {}
        return "N/A"
    }

    $v_node = Get-Ver-Sync "node" "-v"
    $v_java = Get-Ver-Sync "java" "-version"
    $v_php  = Get-Ver-Sync "php" "-v"
    $v_go   = Get-Ver-Sync "go" "version"
    $v_rust = Get-Ver-Sync "rustc" "--version"
    $weather = Get-WeatherData $WeatherConfig

    $newsTitle = "Offline mode"
    $newsUrl = ""
    $articlesList = @()
    try {
        $response = Invoke-RestMethod -Uri "https://api.hnpwa.com/v0/news/1.json" -TimeoutSec 3
        # Cache up to 20 articles
        foreach ($item in ($response | Select-Object -First 20)) {
            $url = $item.url
            if ($url -and $url -like "item?id=*") {
                $url = "https://news.ycombinator.com/" + $url
            }
            $articlesList += @{ title = $item.title; url = $url }
        }
        if ($articlesList.Count -gt 0) {
            $article = $articlesList | Get-Random
            $newsTitle = $article.title
            $newsUrl = $article.url
        }
    } catch {}

    $cacheObj = @{
        timestamp = (Get-Date).ToString("o")
        node = $v_node
        java = $v_java
        php = $v_php
        go = $v_go
        rust = $v_rust
        weather = $weather
        weatherLocation = $weatherLocation
        articles = $articlesList
    }
    $cacheObj | ConvertTo-Json | Out-File -FilePath $cacheFile -Encoding utf8 -Force
    $needsUpdate = $false
}

if ($needsUpdate) {
    $bgScript = {
        param($path, $weatherConfig)
        function Get-Ver ($cmd, $arg) {
            try {
                if (Get-Command $cmd -ErrorAction SilentlyContinue) {
                    $out = & $cmd $arg 2>&1 | Out-String
                    if ($out -match '"([^"]+)"\s+(.*LTS.*)') { return "$($matches[1]) $($matches[2])".Trim() }
                    elseif ($out -match '(\d+\.\d+\.\d+)') { return $matches[0] }
                    elseif ($out -match '(\d+\.\d+)') { return $matches[0] }
                    elseif ($out -match '(\d+)') { return $matches[0] }
                }
            } catch {}
            return "N/A"
        }
        $v_n = Get-Ver "node" "-v"
        $v_j = Get-Ver "java" "-version"
        $v_p = Get-Ver "php" "-v"
        $v_g = Get-Ver "go" "version"
        $v_r = Get-Ver "rustc" "--version"
        $weather = @{
            City = $weatherConfig.City
            Temperature = "N/A"
            Description = "Sin datos"
            WeatherCode = -1
        }
        if ($weatherConfig.Enabled) {
            try {
                $latitude = $weatherConfig.Latitude.ToString([Globalization.CultureInfo]::InvariantCulture)
                $longitude = $weatherConfig.Longitude.ToString([Globalization.CultureInfo]::InvariantCulture)
                $unitQuery = if ($weatherConfig.Units -eq "fahrenheit") { "fahrenheit" } else { "celsius" }
                $weatherUrl = "https://api.open-meteo.com/v1/forecast?latitude=$latitude&longitude=$longitude&current=temperature_2m,weather_code,is_day&temperature_unit=$unitQuery&timezone=auto"
                $response = Invoke-RestMethod -Uri $weatherUrl -TimeoutSec 5
                $description = switch ([int]$response.current.weather_code) {
                    0 { "Despejado" }
                    { $_ -in 1, 2 } { "Parcialmente nublado" }
                    3 { "Nublado" }
                    { $_ -in 45, 48 } { "Neblina" }
                    { $_ -in 51, 53, 55, 56, 57 } { "Llovizna" }
                    { $_ -in 61, 63, 65, 66, 67, 80, 81, 82 } { "Lluvia" }
                    { $_ -in 71, 73, 75, 77, 85, 86 } { "Nieve" }
                    { $_ -in 95, 96, 99 } { "Tormenta" }
                    default { "Clima variable" }
                }
                $weather = @{
                    City = $weatherConfig.City
                    Temperature = [math]::Round([double]$response.current.temperature_2m)
                    Description = $description
                    WeatherCode = [int]$response.current.weather_code
                }
            } catch {}
        }

        $articlesList = @()
        try {
            $response = Invoke-RestMethod -Uri "https://api.hnpwa.com/v0/news/1.json" -TimeoutSec 5
            foreach ($item in ($response | Select-Object -First 20)) {
                $url = $item.url
                if ($url -and $url -like "item?id=*") {
                    $url = "https://news.ycombinator.com/" + $url
                }
                $articlesList += @{ title = $item.title; url = $url }
            }
        } catch {}

        $cacheObj = @{
            timestamp = (Get-Date).ToString("o")
            node = $v_n
            java = $v_j
            php = $v_p
            go = $v_g
            rust = $v_r
            weather = $weather
            weatherLocation = "$($weatherConfig.City)|$($weatherConfig.Latitude)|$($weatherConfig.Longitude)|$($weatherConfig.Units)"
            articles = $articlesList
        }
        $cacheObj | ConvertTo-Json | Out-File -FilePath $path -Encoding utf8 -Force
    }

    if (Get-Command Start-Job -ErrorAction SilentlyContinue) {
        Start-Job -ScriptBlock $bgScript -ArgumentList $cacheFile, $WeatherConfig | Out-Null
    } elseif (Get-Command Start-ThreadJob -ErrorAction SilentlyContinue) {
        Start-ThreadJob -ScriptBlock $bgScript -ArgumentList $cacheFile, $WeatherConfig | Out-Null
    } else {
        & $bgScript $cacheFile $WeatherConfig
    }
}

# --- Dynamic System Stats ---
$hour = (Get-Date).Hour
$greeting = if ($hour -lt 6) { "Buenas noches" } elseif ($hour -lt 12) { "Buenos días" } elseif ($hour -lt 19) { "Buenas tardes" } else { "Buenas noches" }
$timeNow = Get-Date -Format "HH:mm:ss"
$dateNow = Get-Date -Format "dddd, dd 'de' MMMM"

$memQuery = Get-CimInstance Win32_OperatingSystem -Property TotalVisibleMemorySize, FreePhysicalMemory
$totalRAM = [math]::Round($memQuery.TotalVisibleMemorySize / 1MB, 2)
$freeRAM  = [math]::Round($memQuery.FreePhysicalMemory / 1MB, 2)
$usedRAM  = [math]::Round($totalRAM - $freeRAM, 2)
$ramPercent = [math]::Round(($usedRAM / $totalRAM) * 100, 0)

# RAM Bar
$barLen = 12
$filled = [math]::Round(($ramPercent / 100) * $barLen)
$empty = $barLen - $filled

# Extract News Host
$newsHost = ""
if ($newsUrl) {
    try {
        $uri = [System.Uri]$newsUrl
        $newsHost = " ($($uri.Host))"
    } catch {}
}

# Truncate news title
$maxNewsLen = 45
$newsDisp = $newsTitle
if ($newsDisp.Length -gt $maxNewsLen) {
    $newsDisp = $newsDisp.Substring(0, $maxNewsLen - 3) + "..."
}

# Output UI using a compact TUI-style frame.
$javaDisplay = $v_java
if ($javaDisplay -match '(\d+(?:\.\d+)+)') {
    $javaDisplay = $matches[1]
}

$toolItems = @(
    @{ Icon = $i_node; Name = "Node"; Version = $v_node }
    @{ Icon = $i_java; Name = "Java"; Version = $javaDisplay }
    @{ Icon = $i_php;  Name = "PHP";  Version = $v_php }
    @{ Icon = $i_go;   Name = "Go";   Version = $v_go }
    @{ Icon = $i_rust; Name = "Rust"; Version = $v_rust }
)

$newsLine = "$i_news  $newsDisp"
$terminalWidth = 120
try {
    $terminalWidth = $Host.UI.RawUI.WindowSize.Width
} catch {}

$maxPanelWidth = [math]::Max(40, [math]::Min(78, $terminalWidth - 10))
$linkWidth = if ($newsUrl) { 10 + $newsUrl.Length } else { 0 }
$desiredPanelWidth = [math]::Max(68, $linkWidth)
$desiredPanelWidth = [math]::Max($desiredPanelWidth, $newsLine.Length)
$panelWidth = [int][math]::Min($maxPanelWidth, $desiredPanelWidth)
$script:panelWidth = $panelWidth
$panelBorder = "  +" + ("-" * ($panelWidth + 2)) + "+"
$panelBottom = "  ╰" + ("─" * ($panelWidth + 2)) + "╯"

function Write-PanelLine {
    param(
        [string]$Text = "",
        [ConsoleColor]$Color = [ConsoleColor]::White
    )

    if ($Text.Length -gt $script:panelWidth) {
        $Text = $Text.Substring(0, $script:panelWidth - 3) + "..."
    }

    $line = $Text.PadRight($script:panelWidth)
    Write-Host "  │ " -ForegroundColor DarkCyan -NoNewline
    Write-Host $line -ForegroundColor $Color -NoNewline
    Write-Host " │" -ForegroundColor DarkCyan
}

function Write-PanelColumns {
    param(
        [string]$Left = "",
        [string]$Right = "",
        [ConsoleColor]$Color = [ConsoleColor]::White
    )

    $columnWidth = [math]::Floor(($script:panelWidth - 3) / 2)
    if ($Left.Length -gt $columnWidth) {
        $Left = $Left.Substring(0, $columnWidth - 3) + "..."
    }
    if ($Right.Length -gt $columnWidth) {
        $Right = $Right.Substring(0, $columnWidth - 3) + "..."
    }
    Write-PanelLine ($Left.PadRight($columnWidth) + " │ " + $Right) $Color
}

function Format-Tool {
    param($Tool)

    return "$($Tool.Icon)  $($Tool.Name.PadRight(5)) $($Tool.Version)"
}

function Write-PanelLink {
    param([string]$Url)

    $prefix = "LINK     "
    $indent = "         "
    $remaining = $Url
    $firstLine = $true
    $available = $script:panelWidth - $prefix.Length

    while ($remaining.Length -gt 0) {
        $chunkLength = [math]::Min($available, $remaining.Length)
        if ($firstLine) {
            Write-PanelLine ($prefix + $remaining.Substring(0, $chunkLength)) Cyan
            $firstLine = $false
        } else {
            Write-PanelLine ($indent + $remaining.Substring(0, $chunkLength)) Cyan
        }
        $remaining = $remaining.Substring($chunkLength)
        $available = $script:panelWidth - $indent.Length
    }
}

Write-Host ""
Write-Host "  ╔╦╗╔═╗╦  ╦╔═╗╦╔╦╗╔═╗  ╔╦╗╔═╗╦═╗╔╦╗╦╔╗╔╔═╗╦  " -ForegroundColor Cyan
Write-Host "   ║║║╣ ╚╗╔╝║  ║ ║ ║ ║   ║ ║╣ ╠╦╝║║║║║║║╠═╣║  " -ForegroundColor Cyan
Write-Host "  ═╩╝╚═╝ ╚╝ ╚═╝╩ ╩ ╚═╝   ╩ ╚═╝╩╚═╩ ╩╩╝╚╝╩ ╩╩═╝" -ForegroundColor Cyan
$unitSymbol = if ($WeatherConfig.Units -eq "fahrenheit") { "°F" } else { "°C" }
$dataTop = "  +" + ("-" * ($panelWidth + 2)) + "+"
Write-Host $dataTop -ForegroundColor DarkCyan
Write-PanelLine "$greeting, $user" DarkGray
Write-PanelLine "$i_weather  $($weather.City) $c_dot $($weather.Temperature)$unitSymbol $c_dot $($weather.Description)" Yellow
Write-PanelLine "$i_clock  $dateNow $c_dot $timeNow" Cyan
Write-Host $panelBorder -ForegroundColor DarkCyan

Write-PanelColumns "SYSTEM" "TOOLCHAIN" DarkCyan
if ($script:panelWidth -ge 60) {
    Write-PanelColumns "$i_user  USER     $user" (Format-Tool $toolItems[0]) Cyan
    Write-PanelColumns "   PC       $pc" (Format-Tool $toolItems[1]) White
    Write-PanelColumns ("$i_ram  RAM      " + ($c_fb.ToString() * $filled) + ($c_ls.ToString() * $empty)) (Format-Tool $toolItems[2]) Green
    Write-PanelColumns "   USAGE    ${usedRAM}/${totalRAM} GB  ${ramPercent}%" (Format-Tool $toolItems[3]) White
    Write-PanelColumns "" (Format-Tool $toolItems[4]) White
} else {
    Write-PanelLine "SYSTEM"
    Write-PanelLine "$i_user  USER   $user@$pc" Cyan
    Write-PanelLine ("$i_ram  RAM    " + ($c_fb.ToString() * $filled) + ($c_ls.ToString() * $empty) + "  ${ramPercent}%") Green
    Write-PanelLine "TOOLCHAIN"
    foreach ($tool in $toolItems) { Write-PanelLine (Format-Tool $tool) White }
}

Write-PanelLine "SIGNAL" DarkCyan
Write-PanelColumns $newsLine "$i_link ${newsHost}" White
if ($newsUrl) { Write-PanelLink $newsUrl }

Write-Host $panelBorder -ForegroundColor DarkCyan
Write-Host ""


