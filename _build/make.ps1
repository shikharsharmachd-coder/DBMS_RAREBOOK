# Builds report.docx and report.pdf from data.json (run from anywhere)
$b = "D:\DBMS_RareBook\_build"
Set-Location $b
node build.js data.json er_new.png report_raw.docx
if (-not $?) { exit 1 }
$w = New-Object -ComObject Word.Application
$w.Visible = $false
try {
  $d = $w.Documents.Open("$b\report_raw.docx")
  $d.TablesOfContents | ForEach-Object { $_.Update() }
  $d.Repaginate()
  $d.TablesOfContents | ForEach-Object { $_.Update() }
  $d.SaveAs2("$b\report.docx", 16)
  $d.ExportAsFixedFormat("$b\report.pdf", 17, $false, 0, 0, 1, 1, 0, $true, $true, 1, $false, $true, $false)
  $d.Close($false)
} finally { $w.Quit() }
python -c "import pymupdf,os;print(len(pymupdf.open('report.pdf')),'pages',round(os.path.getsize('report.pdf')/1024),'KB')"
