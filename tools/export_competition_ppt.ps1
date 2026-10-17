$ErrorActionPreference = 'Stop'
$rootPath = Split-Path $PSScriptRoot -Parent
$deckPath = Join-Path $rootPath 'doc\报告\初赛技术汇报_14页.pptx'
$pdfPath = Join-Path $rootPath 'doc\报告\初赛技术汇报_14页.pdf'
$previewPath = Join-Path $rootPath 'doc\报告\初赛技术汇报_预览'
New-Item -ItemType Directory -Path $previewPath -Force | Out-Null
$powerpointApp = New-Object -ComObject PowerPoint.Application
$presentation = $null
try {
    $presentation = $powerpointApp.Presentations.Open($deckPath, $true, $false, $false)
    $presentation.SaveAs($pdfPath, 32)
    for ($slideIndex = 1; $slideIndex -le $presentation.Slides.Count; $slideIndex++) {
        $imagePath = Join-Path $previewPath ('slide_{0:D2}.png' -f $slideIndex)
        $presentation.Slides.Item($slideIndex).Export($imagePath, 'PNG', 1600, 900)
    }
    Write-Output ('Exported {0} slides and PDF.' -f $presentation.Slides.Count)
}
finally {
    if ($null -ne $presentation) { $presentation.Close() }
    $powerpointApp.Quit()
    [System.Runtime.InteropServices.Marshal]::ReleaseComObject($powerpointApp) | Out-Null
}
