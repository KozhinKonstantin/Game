# Pixel-art generator for "The Hive" (ASCII-only: Windows PowerShell 5.1 reads
# UTF-8 without BOM as ANSI, so no non-ASCII characters here).
# Draws PNG sheets into game/assets/sprites/ and writes SpriteFrames .tres next to them.
# Run:  powershell -ExecutionPolicy Bypass -File tools/gen_sprites.ps1

Add-Type -AssemblyName System.Drawing

$root       = Split-Path -Parent $PSScriptRoot
$spritesDir = Join-Path $root "game\assets\sprites"
New-Item -ItemType Directory -Path $spritesDir -Force | Out-Null

function New-Color([string]$hex) {
    $h = $hex.TrimStart('#')
    [System.Drawing.Color]::FromArgb(255,
        [Convert]::ToInt32($h.Substring(0, 2), 16),
        [Convert]::ToInt32($h.Substring(2, 2), 16),
        [Convert]::ToInt32($h.Substring(4, 2), 16))
}

function New-Palette([hashtable]$map) {
    $pal = @{}
    foreach ($k in $map.Keys) { $pal[[string]$k] = New-Color $map[$k] }
    return $pal
}

function Draw-Art($bmp, [string[]]$art, [int]$ox, [int]$oy, [hashtable]$pal) {
    for ($y = 0; $y -lt $art.Count; $y++) {
        $row = $art[$y]
        for ($x = 0; $x -lt $row.Length; $x++) {
            $ch = [string]$row[$x]
            if ($pal.ContainsKey($ch)) {
                $bmp.SetPixel($ox + $x, $oy + $y, $pal[$ch])
            }
        }
    }
}

function Shift-Up([string[]]$art) {
    $h = $art.Count
    $blank = '.' * $art[0].Length
    $res = @()
    for ($i = 1; $i -lt $h; $i++) { $res += $art[$i] }
    $res += $blank
    return $res
}

function Mirror([string[]]$art) {
    $res = @()
    foreach ($row in $art) {
        $chars = $row.ToCharArray()
        [array]::Reverse($chars)
        $res += (-join $chars)
    }
    return $res
}

function Save-Bmp($bmp, [string]$path) {
    $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
}

function Write-SpriteFrames([string]$outFile, [string]$texturePath, [array]$anims) {
    # $anims: array of @{ name; loop; speed; regions = @(@(x,y,w,h), ...) }
    $subCount = 0
    foreach ($a in $anims) { $subCount += $a.regions.Count }
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add("[gd_resource type=`"SpriteFrames`" load_steps=$($subCount + 2) format=3]")
    $lines.Add("")
    $lines.Add("[ext_resource type=`"Texture2D`" path=`"$texturePath`" id=`"1`"]")
    $lines.Add("")

    $idx = 0
    foreach ($a in $anims) {
        foreach ($r in $a.regions) {
            $lines.Add("[sub_resource type=`"AtlasTexture`" id=`"AtlasTexture_$idx`"]")
            $lines.Add("atlas = ExtResource(`"1`")")
            $lines.Add("region = Rect2($($r[0]), $($r[1]), $($r[2]), $($r[3]))")
            $lines.Add("")
            $idx++
        }
    }

    $lines.Add("[resource]")
    $animBlocks = @()
    $idx = 0
    foreach ($a in $anims) {
        $frameBlocks = @()
        foreach ($r in $a.regions) {
            $frameBlocks += "{`n`"duration`": 1.0,`n`"texture`": SubResource(`"AtlasTexture_$idx`")`n}"
            $idx++
        }
        $loopText = if ($a.loop) { "true" } else { "false" }
        $animBlocks += "{`n`"frames`": [$($frameBlocks -join ', ')],`n`"loop`": $loopText,`n`"name`": &`"$($a.name)`",`n`"speed`": $($a.speed)`n}"
    }
    $lines.Add("animations = [" + ($animBlocks -join ", ") + "]")

    [System.IO.File]::WriteAllText($outFile, ($lines -join "`n") + "`n", [System.Text.UTF8Encoding]::new($false))
}

# ============================ PLAYER ============================
$palPlayer = New-Palette @{
    'M' = '#4a3a24'; 'S' = '#efe6d0'; 'V' = '#26301c'; 'g' = '#8ab04a'; 'B' = '#5c4a2e'
}

$artDown = @(
    '................',
    '.....MMMMMM.....',
    '....MSSSSSSM....',
    '....MSVVVVSM....',
    '....MSVggVSM....',
    '....MSSSSSSM....',
    '.....MSSSSM.....',
    '...SSSSSSSSSS...',
    '..SSSSSSSSSSSS..',
    '..SSSSSSSSSSSS..',
    '..SSSSSSSSSSSS..',
    '..SSSSSSSSSSSS..',
    '...SSSSSSSSSS...',
    '....SS....SS....',
    '....BB....BB....',
    '................'
)

$artUp = @(
    '................',
    '.....MMMMMM.....',
    '....MSSSSSSM....',
    '....MSSSSSSM....',
    '....MSSSSSSM....',
    '....MSSSSSSM....',
    '.....MSSSSM.....',
    '...SSSSSSSSSS...',
    '..SSSSSSSSSSSS..',
    '..SSSSSSSSSSSS..',
    '..SSSSSSSSSSSS..',
    '..SSSSSSSSSSSS..',
    '...SSSSSSSSSS...',
    '....SS....SS....',
    '....BB....BB....',
    '................'
)

$artLeft = @(
    '................',
    '....MMMMM.......',
    '...MSSSSSM......',
    '...MSVVVSM......',
    '...MSVggSM......',
    '...MSSSSSM......',
    '....MSSSM.......',
    '...SSSSSSSS.....',
    '..SSSSSSSSSS....',
    '..SSSSSSSSSS....',
    '..SSSSSSSSSS....',
    '..SSSSSSSSSS....',
    '...SSSSSSSS.....',
    '....SS.SS.......',
    '....BB.BB.......',
    '................'
)
$artRight = Mirror $artLeft

$bmp = New-Object System.Drawing.Bitmap(64, 64)
$dirArts = @($artDown, $artUp, $artLeft, $artRight)
for ($d = 0; $d -lt 4; $d++) {
    $base = $dirArts[$d]
    $bob  = Shift-Up $base
    $frames = @($base, $bob, $base, $bob)
    for ($f = 0; $f -lt 4; $f++) {
        Draw-Art $bmp $frames[$f] ($f * 16) ($d * 16) $palPlayer
    }
}
Save-Bmp $bmp (Join-Path $spritesDir "player.png")

$playerAnims = @()
$dirNames = @('down', 'up', 'left', 'right')
for ($d = 0; $d -lt 4; $d++) {
    $regions = @()
    for ($f = 0; $f -lt 4; $f++) { $regions += ,@(($f * 16), ($d * 16), 16, 16) }
    $playerAnims += @{ name = $dirNames[$d]; loop = $true; speed = 8.0; regions = $regions }
}
# idle = first "down" frame, side = "right" for diagonals
$idleRegions = @()
$idleRegions += ,@(0, 0, 16, 16)
$playerAnims += @{ name = 'idle'; loop = $true; speed = 1.0; regions = $idleRegions }

$sideRegions = @()
for ($f = 0; $f -lt 4; $f++) { $sideRegions += ,@(($f * 16), 48, 16, 16) }
$playerAnims += @{ name = 'side'; loop = $true; speed = 8.0; regions = $sideRegions }
Write-SpriteFrames (Join-Path $spritesDir "player_frames.tres") "res://assets/sprites/player.png" $playerAnims

# ============================ BEETLE ============================
$palBeetle = New-Palette @{
    'E' = '#3a2a18'; 'S' = '#8a6a3a'; 'L' = '#2a2018'
}
$artBeetle = @(
    '................',
    '.....EEEEEE.....',
    '...EESSSSSSEE...',
    '..ESSSSSSSSSSE..',
    '.ESSSSSSSSSSSSE.',
    '.ESLLSSSSSSLLSE.',
    '.ESSSSSSSSSSSSE.',
    '.ESSSSSSSSSSSSE.',
    '..ESSSSSSSSSSE..',
    '...EESSSSSSEE...',
    '....EEEEEEEE....',
    '..L..L....L..L..',
    '................'
)
$bmp = New-Object System.Drawing.Bitmap(32, 16)
Draw-Art $bmp $artBeetle 0 0 $palBeetle
Draw-Art $bmp (Shift-Up $artBeetle) 16 0 $palBeetle
Save-Bmp $bmp (Join-Path $spritesDir "beetle.png")
Write-SpriteFrames (Join-Path $spritesDir "beetle_frames.tres") "res://assets/sprites/beetle.png" @(
    @{ name = 'walk'; loop = $true; speed = 6.0; regions = @(@(0, 0, 16, 16), @(16, 0, 16, 16)) }
)

# ============================ FLY ============================
$palFly = New-Palette @{
    'W' = '#cfc4e8'; 'B' = '#5a3f6a'; 'E' = '#ff5fbf'
}
$artFly1 = @(
    '................',
    '....WW....WW....',
    '...WWWW..WWWW...',
    '...WWWW..WWWW...',
    '....WW....WW....',
    '......BBBB......',
    '.....BBBBBB.....',
    '....BBBBBBBB....',
    '....BBEEBBBB....',
    '.....BBBBBB.....',
    '......BBBB......',
    '................'
)
$artFly2 = @(
    '................',
    '...WW......WW...',
    '..WWWW....WWWW..',
    '..WWWW....WWWW..',
    '...WW......WW...',
    '......BBBB......',
    '.....BBBBBB.....',
    '....BBBBBBBB....',
    '....BBEEBBBB....',
    '.....BBBBBB.....',
    '......BBBB......',
    '................'
)
$bmp = New-Object System.Drawing.Bitmap(32, 16)
Draw-Art $bmp $artFly1 0 0 $palFly
Draw-Art $bmp $artFly2 16 0 $palFly
Save-Bmp $bmp (Join-Path $spritesDir "fly.png")
Write-SpriteFrames (Join-Path $spritesDir "fly_frames.tres") "res://assets/sprites/fly.png" @(
    @{ name = 'fly'; loop = $true; speed = 12.0; regions = @(@(0, 0, 16, 16), @(16, 0, 16, 16)) }
)

# ============================ SPIDER ============================
$palSpider = New-Palette @{
    'B' = '#2f2f38'; 'E' = '#ff5fbf'; 'L' = '#1a1a20'
}
$artSpider = @(
    '................',
    '..L..L....L..L..',
    '...L.L....L.L...',
    '....BBBBBBBB....',
    '...BBBBBBBBBB...',
    '..BBBBBBBBBBBB..',
    '..BBBBBBBBBBBB..',
    '..BBEEBBBBEEBB..',
    '..BBBBBBBBBBBB..',
    '...BBBBBBBBBB...',
    '....BBBBBBBB....',
    '...L.L....L.L...',
    '..L..L....L..L..',
    '................'
)
$bmp = New-Object System.Drawing.Bitmap(32, 16)
Draw-Art $bmp $artSpider 0 0 $palSpider
Draw-Art $bmp (Shift-Up $artSpider) 16 0 $palSpider
Save-Bmp $bmp (Join-Path $spritesDir "spider.png")
Write-SpriteFrames (Join-Path $spritesDir "spider_frames.tres") "res://assets/sprites/spider.png" @(
    @{ name = 'walk'; loop = $true; speed = 6.0; regions = @(@(0, 0, 16, 16), @(16, 0, 16, 16)) }
)

# ============================ BOSS (larva) ============================
$palBoss = New-Palette @{
    'L' = '#b8a45a'; 'S' = '#d8c46a'; 'E' = '#26301c'
}
$artBoss = @(
    '................',
    '.....LLLLLL.....',
    '...LLSSSSSSLL...',
    '..LSSSSSSSSSSL..',
    '..LSSSSSSSSSSL..',
    '.LSSSSSSSSSSSSL.',
    '.LSSSSSSSSSSSSL.',
    '.LSSSSSSSSSSSSL.',
    '.LSSSSSSSSSSSSL.',
    '..LSSSSSSSSSSL..',
    '..LSSSSSSSSSSL..',
    '...LLSSSSSSLL...',
    '.....LLLLLL.....',
    '................'
)
$bmp = New-Object System.Drawing.Bitmap(32, 16)
Draw-Art $bmp $artBoss 0 0 $palBoss
Draw-Art $bmp (Shift-Up $artBoss) 16 0 $palBoss
Save-Bmp $bmp (Join-Path $spritesDir "boss_larva.png")
Write-SpriteFrames (Join-Path $spritesDir "boss_larva_frames.tres") "res://assets/sprites/boss_larva.png" @(
    @{ name = 'idle'; loop = $true; speed = 3.0; regions = @(@(0, 0, 16, 16), @(16, 0, 16, 16)) }
)

# ============================ BULLET / HEART ============================
$palBullet = New-Palette @{ 'Y' = '#d8e86a'; 'W' = '#f4ffc8' }
$artBullet = @(
    '........',
    '..YYYY..',
    '.YWWWWY.',
    'YWWWWWWY',
    'YWWWWWWY',
    '.YWWWWY.',
    '..YYYY..',
    '........'
)
$bmp = New-Object System.Drawing.Bitmap(8, 8)
Draw-Art $bmp $artBullet 0 0 $palBullet
Save-Bmp $bmp (Join-Path $spritesDir "bullet.png")

$palHeart = New-Palette @{ 'H' = '#e05a4f'; 'W' = '#f4a0a0' }
$artHeart = @(
    '............',
    '..HH....HH..',
    '.HWHH..HHHH.',
    'HWHHHHHHHHHH',
    'HHHHHHHHHHHH',
    'HHHHHHHHHHHH',
    '.HHHHHHHHHH.',
    '..HHHHHHHH..',
    '...HHHHHH...',
    '....HHHH....',
    '.....HH.....',
    '............'
)
$bmp = New-Object System.Drawing.Bitmap(12, 12)
Draw-Art $bmp $artHeart 0 0 $palHeart
Save-Bmp $bmp (Join-Path $spritesDir "heart.png")

Write-Host "Done: $spritesDir"
Get-ChildItem $spritesDir | Select-Object Name, Length | Format-Table -AutoSize