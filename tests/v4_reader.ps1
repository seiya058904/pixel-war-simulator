# Regenerate the offline reader with PowerShell 7.
$ErrorActionPreference = 'Stop'
$docs = Join-Path (Split-Path $PSScriptRoot -Parent) 'docs/v4'
$body = (ConvertFrom-Markdown -LiteralPath (Join-Path $docs '旗舰开发报告.md')).Html
$review = (ConvertFrom-Markdown -LiteralPath (Join-Path $docs '40项验收.md')).Html
$body = $body.Replace('id="','id="r-').Replace('href="40%E9%A1%B9%E9%AA%8C%E6%94%B6.md"','href="#review"')
$review = $review.Replace('href="%E6%97%97%E8%88%B0%E5%BC%80%E5%8F%91%E6%8A%A5%E5%91%8A.md"','href="#top"')
$review = $review.Replace('<td>部分完成</td>','<td class="part">部分完成</td>').Replace('<td>经论证调整</td>','<td class="change">经论证调整</td>')
$review = $review -replace '<tr>\s*<td>([A-D]\d\d) ', '<tr id="$1"><td><a href="#$1">$1</a><br>'
$body = $body -replace '<img src="([^"]+)"([^>]+)>','<a href="$1"><img loading="lazy" src="$1"$2></a>'
$layout = @'
<!DOCTYPE html>
<html lang="zh-Hans"><head><meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>像素战争模拟器 4.0 · 开发报告与 40 项验收</title>
<link rel="icon" href="../../assets/crest.svg">
<style>
:root{--ink:#162d35;--gold:#eab963;--cyan:#006660;--red:#a23023}
*{box-sizing:border-box}html{scroll-padding-top:84px}body{margin:0;color:var(--ink);background:#f8f6ee;font:16px/1.9 "Microsoft YaHei UI",sans-serif;overflow-wrap:anywhere}
nav{position:sticky;top:0;background:#0f252d;color:white;z-index:2;border-bottom:3px solid var(--gold)}
nav div{display:flex;align-items:center;gap:clamp(16px,3vw,44px);height:62px;padding:0 5vw;max-width:1650px;margin:auto;overflow:auto;white-space:nowrap}
nav a{color:#efefdf;font-size:15px;text-decoration:none}nav a:first-child{color:var(--gold);font-weight:bold;letter-spacing:2px;margin-right:auto;display:flex;align-items:center;gap:9px}
nav a:hover{color:white;text-decoration:underline}a{color:var(--cyan);text-underline-offset:.25em;text-decoration-thickness:1px}a:hover{color:var(--red)}
main,section{margin:auto;padding:1rem 5vw 4rem;max-width:1220px}section{max-width:1650px;border-top:4px double #af9b6d}
main p,main li,section p{max-width:900px}main p,main ul,main ol,main h1,main h2,section>p,section>h1,section>h2{margin-left:auto;margin-right:auto}
h1,h2{max-width:900px;font-family:"Source Han Serif SC","SimSun",serif;line-height:1.35}
h1{font-size:clamp(26px,3.7vw,46px);margin-top:2.5rem;margin-bottom:.65rem}
h1+p strong{color:var(--red);font-size:15px;letter-spacing:.07em}
h2{border-left:6px solid var(--red);padding-left:1rem;margin-top:3.2rem;font-size:clamp(22px,2.7vw,29px)}
img{display:block;width:100%;height:auto}main img{border:1px solid #324445;border-radius:3px;background:var(--ink);margin:1.6em auto}
main p:has(img){max-width:none}ul,ol{max-width:940px}li{margin-bottom:.7rem}li::marker{color:var(--red)}
.frame{overflow:auto;margin:1.7rem auto}table{width:100%;border-spacing:0;text-align:left;font-size:15px;line-height:1.66;font-variant-numeric:tabular-nums}
td,th{vertical-align:top;padding:13px clamp(10px,1.1vw,19px);border-bottom:1px solid #d8d5c8}th{white-space:nowrap;color:white;background:var(--ink)}
td:first-child{font-weight:bold}tbody tr:nth-child(even){background:#edece2}tbody tr:hover,tr:target{background:#fbe8b5!important}
section table{min-width:1090px;table-layout:fixed}section th:first-child,section th:nth-child(2){width:116px}section th:nth-child(5){width:13%}
section td:first-child a{color:var(--red);text-decoration:none;letter-spacing:.08em}section td:nth-child(2){font-weight:bold;color:var(--cyan)}
section td.part:nth-child(2){color:#97361c}section td.change:nth-child(2){color:#794713}section td:nth-child(6){color:#40555a}
@media(max-width:780px){body{font-size:15px}nav div{height:52px}nav a{font-size:14px}nav a:first-child{letter-spacing:0}nav img{display:none}main,section{padding-inline:4.5vw}table{min-width:720px}section td:first-child{position:sticky;left:0;background:#fbf8e9;box-shadow:2px 0 0 #c7c3b8}}
@media print{@page{size:A4 landscape;margin:1.2cm}body{background:white;font-size:11pt}nav{display:none}main,section{padding:0}section{break-before:page}.frame{overflow:visible}table,section table{font-size:9pt;min-width:0}tr{break-inside:avoid}td,th{padding:5px}th{color:black}h1,h2{break-after:avoid}main img{max-height:13cm;object-fit:contain}}

#compare button{font:inherit;color:var(--ink);background:#f8f6ee;border:1px solid #b7b098;padding:.15em .9em;border-radius:4px;cursor:pointer;margin:.2em .2em .2em 0}
#compare button[aria-pressed=true]{color:#fbe8b5;background:var(--ink)}
#compare .wedge{position:relative;aspect-ratio:16/9;margin-top:1em;background:var(--ink);overflow:hidden}
#compare .wedge img{position:absolute;object-fit:cover;margin:0;border:0;inset:0;width:100%;height:100%;border-radius:0}
#compare span{position:absolute;top:.8em;left:1em;padding:.1em .7em;color:white;background:#0f252de0;border-radius:4px}
#compare span+span{left:auto;right:1em;color:#fbe8b5}
#compare input{width:100%;margin:10px auto;cursor:ew-resize;accent-color:var(--cyan)}

#compare{scroll-margin-top:12px}
#unitIndex{display:grid;grid-template-columns:repeat(4,1fr);gap:9px;margin:1em auto}
#unitIndex a{color:var(--ink);font-weight:bold;text-align:center;text-decoration:none}
#unitIndex img{margin:0;border:0}
@media(max-width:700px){#unitIndex{grid-template-columns:1fr 1fr}}
</style></head><body id="top">
<nav><div><a href="#top"><img src="../../assets/crest.svg" style="width:32px" alt="">像素战争模拟器</a><a href="#tidelab">借潮实验</a><a href="#lab">军令实验</a><a href="#compare">两代对照</a><a href="#review">40 项验收</a><a href="#a">美术</a><a href="#b">战斗</a><a href="#c">体验</a><a href="#d">工程</a></div></nav>
<main>__REPORT__</main><section id="review">__CHECK__</section>
</body></html>
'@
$page = $layout.Replace('__REPORT__',$body).Replace('__CHECK__',$review).Replace('<table>','<div class="frame"><table>').Replace('</table>','</table></div>')
$compare = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'v4_compare.html') -Encoding utf8 -Raw
$units = @('蟹盾武士','鹭枪卫','狐弓手','獠猪骑','铃巫','焰筒炮手','雷鳐术士','巨鲸锤灵','螳刃刺客','龟甲卫','蛙钩手','鹿鼓师','冰鹤','燧鼠','熊相扑','风鸢弩')
$gallery = '<div id="unitIndex">'
for ($i=0; $i -lt 16; $i++) {$gallery+='<a href="../../media/v4/book'+$i+'.png"><img loading="lazy" alt="'+$units[$i]+'" src="../../media/v4/book'+$i+'.png">'+$units[$i]+'</a>'}
$gallery+='</div>'
$page=$page.Replace('<p>[[DUO]]</p>',$compare).Replace('<p>[[ROSTER]]</p>',$gallery)
$raw=Import-Csv -LiteralPath (Join-Path $docs '../../qa/v4/field/matchups.csv') -Encoding utf8
$matchesRaw = @()
foreach ($row in $raw) {
    $matchesRaw += ,@([int]$row.preset,[int]$row.commanding_team,[int]$row.plan,[int]$row.seed,[int]$row.winner,[int]$row.red,[int]$row.blue,[int]$row.tick)
}
if ($matchesRaw.Count -ne 88) {throw 'Expected 88 simulated results'}
$lab=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'v4_lab.html') -Encoding utf8 -Raw
$page=$page.Replace('<p>[[LAB]]</p>',$lab.Replace('__DATA__',(ConvertTo-Json -Depth 5 -Compress -InputObject $matchesRaw)))
$tide=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'v4_tide.html') -Encoding utf8 -Raw
$branches = @()
foreach ($line in (Get-Content -LiteralPath (Join-Path $docs '../../qa/v4/check_tide4.log') -Encoding utf8)) {
    if ($line -match '^flip #(\d+) tick=(\d+) x=(-?\d+) sign=(-?\d+) alive=\[(\d+), (\d+)\] end=(\d+)$') {
        $branches+=,@([int]$Matches[1],[int]$Matches[2],[int]$Matches[3],[int]$Matches[4],[int]$Matches[5],[int]$Matches[6],[int]$Matches[7])
    }
}
if ($branches.Count -ne 55) {throw 'Expected 55 changed outcomes'}
$page=$page.Replace('<p>[[TIDE]]</p>',$tide.Replace('__TIDE__',(ConvertTo-Json -Depth 5 -Compress -InputObject $branches)))
if (([regex]::Matches($page,'<tr id="[A-D]\d\d">')).Count -ne 40) {throw 'Invalid acceptance rows'}
[IO.File]::WriteAllText((Join-Path $docs '开发报告与验收.html'), $page, [Text.UTF8Encoding]::new($false))
