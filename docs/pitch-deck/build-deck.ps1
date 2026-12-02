# Step 2 of 2: builds the submission deck inside the official AI Builder Cup template with PowerPoint.
# Run render.js first. The template stays local in template/ (gitignored).
#
#   powershell -ExecutionPolicy Bypass -File docs/pitch-deck/build-deck.ps1 -TeamName "..." -TeamLeader "..." -VideoUrl "..."
#   add -White for the white-background version (render with --white first)
#
# The template's slides, header bars, section titles and order are kept. Our slides go into each
# content area as panels, on FlowHub's cream background. The instructions slide and the two optional
# slides (wireframes, implementation cost) are removed; sections with more to say get a second or
# third slide with the same section title.
param(
  [string]$TeamName = '',
  [string]$TeamLeader = '',
  [string]$VideoUrl = '',
  [switch]$White
)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$template = Join-Path $here 'template\AI-Builder-Cup-Submission-Template.pptx'
$suffix = if ($White) { '-white' } else { '' }
$panels = Join-Path $here "build\panels$suffix"
$outPptx = Join-Path $here "FlowHub-AI-Builder-Cup-2026-Deck$suffix.pptx"
$outPdf = Join-Path $here "FlowHub-AI-Builder-Cup-2026-Deck$suffix.pdf"

$Problem = 'Future of Work & Enterprise Productivity'
$GitHub = 'https://github.com/azmfrsdev/flowhub'
$Product = 'https://flowhub-331382621697.asia-southeast1.run.app'
$Explainers = 'https://flowhub-explainers.web.app'
$Cream = 253 + 248 * 256 + 227 * 65536     # FlowHub's page colour, as PowerPoint's BGR integer
$Red = 196 + 40 * 256 + 32 * 65536          # marks a value still to be filled in
$Dot = [char]0x00B7                        # the script stays ASCII; PowerShell 5.1 reads it as ANSI
# Panels sit below the section title and clear the footer bar (which starts at 399 pt).
$PanelLeft = 32; $PanelTop = 80; $PanelWidth = 656

Add-Type -AssemblyName System.Drawing
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'   # fresh names, so a preview open in a viewer never blocks a build
$tmpPptx = Join-Path $here "build\deck$suffix-$stamp.pptx"
$tmpPdf = Join-Path $here "build\deck$suffix-$stamp.pdf"

$pp = New-Object -ComObject PowerPoint.Application
$p = $pp.Presentations.Open($template, -1, -1, 0)   # read-only, untitled copy, no window

# --- structure: template slides 1..16 -> our 18 ---
foreach ($i in 10, 7, 2) { $p.Slides.Item($i).Delete() }          # cost, wireframes, instructions
# now: 1 title, 2 brief, 3 opportunities, 4 features, 5 process, 6 architecture, 7 technologies,
#      8 snapshots, 9 performance, 10 additional, 11 links, 12 spare, 13 thank you
$null = $p.Slides.Item(10).Duplicate(); $null = $p.Slides.Item(10).Duplicate()   # additional x3
$null = $p.Slides.Item(3).Duplicate(); $null = $p.Slides.Item(3).Duplicate()     # opportunities x3
$null = $p.Slides.Item(2).Duplicate()                                            # brief x2
if ($p.Slides.Count -ne 18) { throw "expected 18 slides, got $($p.Slides.Count)" }

function Set-Cream($s) {
  if ($White) { return }   # the white version keeps the template's own background
  $s.FollowMasterBackground = 0
  $s.Background.Fill.Solid()
  $s.Background.Fill.ForeColor.RGB = $Cream
}

function Add-Panel($s, $name, $left, $top, $width) {
  $file = Join-Path $panels "$name.png"
  $img = [System.Drawing.Image]::FromFile($file); $h = $width * $img.Height / $img.Width; $img.Dispose()
  $pic = $s.Shapes.AddPicture($file, 0, -1, $left, $top, $width, $h)
  $pic.Name = "FlowHub panel $name"
  if ($top + $h -gt 398) { throw "$name runs into the footer ($([math]::Round($top + $h)) pt)" }
}

function Set-Title($s, $text) {
  foreach ($sh in $s.Shapes) {
    if ($sh.HasTextFrame -and $sh.TextFrame.HasText) {
      $sh.TextFrame.TextRange.Text = $text; $sh.Height = 28
      $sh.Left = $PanelLeft + 56 * $PanelWidth / 1280 - $sh.TextFrame.MarginLeft   # lines up with the panel's headline
      $sh.Width = 720 - $sh.Left - 12
      return
    }
  }
  throw "no title box on slide $($s.SlideIndex)"
}

# Replaces a label with "label value"; a missing value shows as a red marker to fill in.
function Set-Value($range, $label, $value, $todo) {
  $found = $range.Find($label)
  if (-not $found) { throw "label not found: $label" }
  $text = if ($value) { $value } else { $todo }
  $space = $found.InsertAfter(" ")
  $after = $space.InsertAfter($text)
  if (-not $value) { $after.Font.Color.RGB = $Red }
  return $after
}

# 1. title slide: team details, and FlowHub's mark beside them
$s = $p.Slides.Item(1); Set-Cream $s
foreach ($sh in $s.Shapes) {
  if ($sh.HasTextFrame -and $sh.TextFrame.HasText) {
    $sh.Width = 400   # keeps the details clear of the FlowHub block on the right
    $r = $sh.TextFrame.TextRange
    $null = Set-Value $r 'Team name:' $TeamName '[add the team name]'
    $null = Set-Value $r 'Team leader name:' $TeamLeader '[add the team leader]'
    $null = Set-Value $r 'Problem Statement:' $Problem ''
  }
}
Add-Panel $s '01-brand' 428 238 272

# 2 to 15. content slides
$content = @(
  @(2, 'Brief about the idea', '02-brief-problem'),
  @(3, 'Brief about the idea', '03-brief-idea'),
  @(4, "Opportunities $Dot How different is it from any of the other existing ideas?", '04-opportunities-different'),
  @(5, "Opportunities $Dot How will it be able to solve the problem?", '05-opportunities-solves'),
  @(6, "Opportunities $Dot USP of the proposed solution", '06-opportunities-usp'),
  @(7, 'List of features offered by the solution', '07-features'),
  @(8, 'Process flow diagram or Use-case diagram', '08-process-flow'),
  @(9, 'Architecture diagram of the proposed solution', '09-architecture'),
  @(10, 'Technologies to be used in the solution', '10-technologies'),
  @(11, 'Snapshots of the prototype', '11-snapshots'),
  @(12, 'Prototype Performance report/Benchmarking', '12-benchmarking'),
  @(13, "Additional Details/Future Development $Dot Impact", '13-impact'),
  @(14, "Additional Details/Future Development $Dot Scalability and sustainability", '14-scale'),
  @(15, "Additional Details/Future Development $Dot What comes next", '15-future')
)
foreach ($c in $content) {
  $s = $p.Slides.Item($c[0]); Set-Cream $s; Set-Title $s $c[1]
  Add-Panel $s $c[2] $PanelLeft $PanelTop $PanelWidth
}

# 16. links: the template's list, filled in, with the try-it panel below
$s = $p.Slides.Item(16); Set-Cream $s
foreach ($sh in $s.Shapes) {
  if ($sh.HasTextFrame -and $sh.TextFrame.HasText) {
    $sh.Left = $PanelLeft + 44 * $PanelWidth / 1280 - $sh.TextFrame.MarginLeft
    $r = $sh.TextFrame.TextRange
    # a fourth line, before the product link, for the explainer watch page (its QR is in the panel)
    $null = $r.Find('Final Product Link').InsertBefore("Explainer Videos (8 Short Clips)`r")
    foreach ($pair in @(@('GitHub Public Repository', $GitHub), @('Demo Video Link (3 Minutes)', $VideoUrl), @('Explainer Videos (8 Short Clips)', $Explainers), @('Final Product Link', $Product))) {
      $v = Set-Value $r $pair[0] $pair[1] '[add the video link]'
      if ($pair[1]) { $null = $r.Find($pair[0]).InsertAfter(':'); $v.ActionSettings.Item(1).Hyperlink.Address = $pair[1] }
      else { $null = $r.Find($pair[0]).InsertAfter(':') }
    }
  }
}
Add-Panel $s '16-links' $PanelLeft 166 $PanelWidth

# 17. the spare slide (no section title): sources
$s = $p.Slides.Item(17); Set-Cream $s
Add-Panel $s '17-sources' $PanelLeft 48 $PanelWidth

# 18. thank you: the template's own slide, unchanged

$p.SaveAs($tmpPptx, 24)   # ppSaveAsOpenXMLPresentation
$p.SaveAs($tmpPdf, 32)    # ppSaveAsPDF
$p.Close(); $pp.Quit()
[System.Runtime.InteropServices.Marshal]::ReleaseComObject($pp) | Out-Null
# Built in build/ first, so a copy open in a viewer can't break the build.
foreach ($pair in @(@($tmpPptx, $outPptx), @($tmpPdf, $outPdf))) {
  try { Copy-Item $pair[0] $pair[1] -Force -ErrorAction Stop; "built $($pair[1])" }
  catch { "could not replace $($pair[1]) (open elsewhere?); the new file is $($pair[0])" }
}
