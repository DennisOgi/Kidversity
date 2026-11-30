# Speaks every narration line with a Windows voice, as a placeholder until
# the real voiceover is recorded. Never overwrites a file it did not make
# (your recordings are safe); pass -Force to redo every placeholder.
param([switch]$Force, [string]$Voice = 'Microsoft Zira Desktop', [int]$Rate = 0)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Speech
$root = Join-Path $PSScriptRoot '..\public\tutorial\voice'
$lines = Get-Content (Join-Path $root 'lines.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$markFile = Join-Path $root 'placeholder.json'
$made = @{}
if (Test-Path $markFile) { (Get-Content $markFile -Raw | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $made[$_.Name] = $true } }
$synth = New-Object System.Speech.Synthesis.SpeechSynthesizer
$synth.SelectVoice($Voice)
$synth.Rate = $Rate
$format = New-Object System.Speech.AudioFormat.SpeechAudioFormatInfo(44100, [System.Speech.AudioFormat.AudioBitsPerSample]::Sixteen, [System.Speech.AudioFormat.AudioChannel]::Mono)
foreach ($l in $lines) {
  $dir = Join-Path $root $l.video
  New-Item -ItemType Directory -Force $dir | Out-Null
  $file = Join-Path $dir ($l.beat + '.wav')
  $key = "$($l.video)/$($l.beat)"
  if ((Test-Path $file) -and -not ($Force -and $made.ContainsKey($key))) { continue }
  $synth.SetOutputToWaveFile($file, $format)
  $synth.Speak($l.text)
  $synth.SetOutputToNull()
  $made[$key] = $true
}
$synth.Dispose()
($made | ConvertTo-Json) | Set-Content -Encoding UTF8 $markFile
Write-Host "Placeholder voice ready for $($made.Count) lines."
