# Read-only compatibility scan. No installation, signing, network or app data.
param([string]$Ipa = 'D:\Downloads\TikTok-Plus48.1.0.ipa')
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
if (-not (Test-Path -LiteralPath $Ipa -PathType Leaf)) { throw "IPA not found: $Ipa" }
$report = Join-Path (Split-Path -Parent $Ipa) 'BlockTok-compatibility.txt'
$zip = [IO.Compression.ZipFile]::OpenRead($Ipa)
$lines = New-Object 'System.Collections.Generic.List[string]'
$lines.Add('BlockTok offline compatibility scan v1')
$lines.Add('Only candidate native class/selector names; no runtime account data or request contents.')
$enc = [Text.Encoding]::GetEncoding(28591)
# Select only complete null-delimited identifier strings; never emit arbitrary binary strings.
$rx = [regex]'(?<=\x00)[A-Za-z_$][A-Za-z0-9_$.:]{2,219}(?=\x00)'
$block = [regex]'(?i)(block.{0,24}(user|account|author|relation|profile|service|api|request|manager)|(?:user|account|author|relation|profile).{0,28}block|blacklist|blackList|addToBlack|removeFromBlack|^blockWith|^blockUser|^unblockUser|^setBlock|^isBlocked|^blockStatus)'
$feed = [regex]'(?i)^(?:currentAweme(?:Model)?|currentModel|author(?:Model|User|Info)?|secUid|secUserID|userID|userId|uniqueID|uniqueId|awemeId|itemID|AWEAwemeModel|AWEUserModel|AWENewFeedTableViewController)$'
try {
 foreach($entry in $zip.Entries) {
  if($entry.Length -lt 65536 -or $entry.FullName -notmatch '^Payload/[^/]+\.app/') { continue }
  $leaf = [IO.Path]::GetFileName($entry.FullName)
  if($entry.FullName -match '/(?:PlugIns|Watch)/' -or $leaf -match '\.(?:png|jpg|jpeg|webp|gif|car|mp4|mov|json|plist|bundle|ttf|otf|strings|js|html|zip|dat|pb|bin|lproj)$') {continue}
  $stream = $entry.Open()
  try {
   $header = New-Object byte[] 4
   if($stream.Read($header,0,4) -ne 4){continue}
   $magic = [BitConverter]::ToString($header)
   if($magic -notin @('CF-FA-ED-FE','FE-ED-FA-CF','CE-FA-ED-FE','CA-FE-BA-BE','BE-BA-FE-CA','CA-FE-BA-BF')){continue}
   Write-Host "Inspecting $leaf"
   $found = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
   $buffer = New-Object byte[] 4194304
   $tail = [string][char]0
   while(($n = $stream.Read($buffer,0,$buffer.Length)) -gt 0){
    $chunk = $tail + $enc.GetString($buffer,0,$n)
    foreach($m in $rx.Matches($chunk)){
     $v = $m.Value
     if($block.IsMatch($v) -or $feed.IsMatch($v)){[void]$found.Add($v)}
    }
    $tail = $chunk.Substring([Math]::Max(0,$chunk.Length-240))
   }
   if($found.Count -gt 0){
    $lines.Add("=== $leaf ($($found.Count) candidates) ===")
    foreach($v in ($found | Sort-Object)){ $lines.Add($v) }
   }
  } finally {$stream.Dispose()}
 }
} finally {$zip.Dispose()}
$lines.Add('End of report. Static symbol matches are candidates, not verified callable signatures.')
[IO.File]::WriteAllLines($report,$lines,(New-Object Text.UTF8Encoding($false)))
Write-Host "Report saved: $report"
