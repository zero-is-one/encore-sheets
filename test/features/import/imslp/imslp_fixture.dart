/// A small made-up IMSLP work page, laid out the way the wiki's parse
/// API returns one: tabs of files, then the General Information table.
const imslpWorkHtml = '''
<span id="wpscoresection">
<h2> <span class="mw-headline" id="Sheet_Music">Sheet Music</span></h2>
<div id="wpscore_tabs" class="tabs"><div class="jq-ui-tabs" id="tabScore1"><h3 class="nojs"> <span class="mw-headline">Scores</span></h3>
<h4> <span class="mw-headline" id="Complete">Complete</span></h4>
<div class="we"><div id="IMSLP1001" class="we_file_first">
<div class="we_file_download plainlinks">
<p><b><a rel="nofollow" class="external text" href="https://imslp.org/wiki/Special:ImagefromIndex/1001"><span title="Download this file"><span class="we_file_dlarrwrap"><span class="we_file_dlarrow">&#160;</span></span>Complete Score</span></a></b><br />
<span class="we_file_info2"><span class="hidden"><a href="/images/1/10/PMLP1-Doe_Suite.pdf" class="internal">*</a></span><a href="/wiki/File:PMLP1-Doe_Suite.pdf">#1001</a> - 1.87MB, 13 pp. <span>- <span title="Total number of downloads: 4521"><a href="/wiki/Special:GetFCtrStats/@1001">4521</a>×</span></span></span>
</p></div>
<div class="we_file_info mhs"><p><span class="mh555"><a href="/wiki/IMSLP:File_formats" title="IMSLP:File formats">PDF</a> scanned by someone</span></p></div>
</div><table class="we_edition_info"><tr><td class="we_edition_info_i">
<table border="0">
<tr>
<th>Editor
</th>
<td>First edition
</td></tr>
<tr>
<th>Pub<span class="mh555">lisher</span><span class="ms555">.</span> Info.
</th>
<td>Leipzig: <a href="/wiki/Somebody">Somebody &amp; Sons</a>, 1890. Plate 12.
</td></tr>
<tr>
<th>Copyright
</th>
<td><div class="plainlinks"><a href="/wiki/IMSLP:Public_Domain">Public Domain</a><span class="noanon">&#160;<small>[<a href="#">tag</a>/<a href="#">del</a>]</small></span></div>
</td></tr></table>
</td><td style="padding:0"><div class="we_thumb"><a href="/wiki/File:TN-Doe.jpg" class="image"><img alt="unveil" src="/images/thumb/a/a0/TN-Doe.jpg/400px-TN-Doe.jpg" width="400" height="560" /></a></div></td></tr></table></div>
<div class="we"><div id="IMSLP1002" class="we_file_first">
<div class="we_file_download plainlinks">
<p><b><a href="https://imslp.org/wiki/Special:ImagefromIndex/1002"><span title="Download this file">Complete Score</span></a></b><font size="1"><b> (EU)</b></font><br />
<span class="we_file_info2"><span class="hidden"><a href="/images/2/20/PMLP1-Doe_Suite_Modern.pdf" class="internal">*</a></span><a href="/wiki/File:PMLP1-Doe_Suite_Modern.pdf">#1002</a> - 0.9MB, 8 pp.</span>
</p></div></div><table class="we_edition_info"><tr><td>
<table border="0">
<tr>
<th>Editor
</th>
<td>A. Modern (1950–2020)
</td></tr>
<tr>
<th>Copyright
</th>
<td><div><a href="/wiki/IMSLP:Public_Domain">Public Domain</a></div>
</td></tr></table>
</td></tr></table></div>
</div><div class="jq-ui-tabs hide-until-loaded" id="tabScore3"><h3 class="nojs"> <span class="mw-headline">Parts</span></h3>
<div class="we"><div id="IMSLP1003" class="we_file_first">
<p><b><a href="https://imslp.org/wiki/Special:ImagefromIndex/1003"><span title="Download this file">Violin</span></a></b><br />
<span class="we_file_info2"><span class="hidden"><a href="/images/3/30/PMLP1-Violin.pdf" class="internal">*</a></span><a href="/wiki/File:PMLP1-Violin.pdf">#1003</a> - 120KB, 2 pp.</span></p>
</div><div id="IMSLP1004" class="we_file">
<p><b><a href="https://imslp.org/wiki/Special:ImagefromIndex/1004"><span title="Download this file">Cello</span></a></b><br />
<span class="we_file_info2"><span class="hidden"><a href="/images/4/40/PMLP1-Cello.pdf" class="internal">*</a></span><a href="/wiki/File:PMLP1-Cello.pdf">#1004</a> - 110KB, 2 pp.</span></p>
</div><table class="we_edition_info"><tr><td><table border="0">
<tr>
<th>Copyright
</th>
<td><a href="/wiki/IMSLP:Creative_Commons">Creative Commons Attribution 4.0</a>
</td></tr></table></td></tr></table></div>
</div><div class="jq-ui-tabs hide-until-loaded" id="tabArrTrans"><h3 class="nojs"> <span class="mw-headline">Arrangements and Transcriptions</span></h3>
<h4> <span class="mw-headline">Selections</span></h4>
<h5> <span class="mw-headline">For Guitar (Strummer)</span></h5>
<div class="we"><div id="IMSLP1005" class="we_file_first">
<p><b><a href="https://imslp.org/wiki/Special:ImagefromIndex/1005"><span title="Download this file">No.2 in B<span class="music-symbol">&#x266d;</span>&#160;minor</span></a></b><br />
<span class="we_file_info2"><span class="hidden"><a href="/images/5/50/PMLP1-Guitar.pdf" class="internal">*</a></span><a href="/wiki/File:PMLP1-Guitar.pdf">#1005</a> - 0.3MB, 3 pp.</span></p>
</div><div id="IMSLP1006" class="we_file">
<p><b><a href="https://imslp.org/wiki/Special:ImagefromIndex/1006"><span title="Download this file">Engraving source</span></a></b><br />
<span class="we_file_info2"><span class="hidden"><a href="/images/6/60/PMLP1-Guitar.mscz" class="internal">*</a></span><a href="/wiki/File:PMLP1-Guitar.mscz">#1006</a> - 0.1MB</span></p>
</div><table class="we_edition_info"><tr><td><table border="0">
<tr>
<th>Arranger
</th>
<td><a href="/wiki/Category:Strummer,_Sam">Sam&#32;Strummer</a>
</td></tr>
<tr>
<th>Copyright
</th>
<td>Public Domain
</td></tr></table></td></tr></table></div>
</div><div class="jq-ui-tabs hide-until-loaded" id="tabScore4"><h3 class="nojs">Libretti</h3>
<div class="we"><div id="IMSLP1007" class="we_file_first">
<p><b><a href="https://imslp.org/wiki/Special:ImagefromIndex/1007"><span>Text</span></a></b>
<span class="hidden"><a href="/images/7/70/PMLP1-Text.pdf">*</a></span><a>#1007</a> - 0.1MB, 1 pp.</p>
</div></div>
</div></div></span>
<h2><span class="mw-headline" id="General_Information">General Information</span></h2>
<div class="wi_body"><table border="0">
<tr>
<th class="wi_head">Work Title
</th>
<td class="wi_head">Little Suite
</td></tr>
<tr>
<th>Composer
</th>
<td><a href="/wiki/Category:Doe,_Jane" title="Category:Doe, Jane">Doe, Jane</a>
</td></tr>
<tr>
<th><span class="mh555">Opus/Catalogue Number</span><span class="ms555">Op./Cat. No.</span>
</th>
<td>Op.7
</td></tr>
<tr>
<th><span class="mh555">Movements/Sections</span><span class="ms555">Mov'ts/Sec's</span>
</th>
<td>3 pieces:
<dl><dd>1. Prelude (B-flat minor)
</dd><dd>2. Air (B-flat minor)
</dd></dl>
</td></tr>
<tr>
<th><span class="mh555">Year/Date of Composition</span><span class="ms555">Y/D of Comp.</span>
</th>
<td>1888
</td></tr>
<tr>
<th>Piece Style
</th>
<td><a href="/wiki/Category:Romantic_style">Romantic</a>
</td></tr>
<tr>
<th>Instrumentation
</th>
<td>violin, cello
</td></tr></table></div>
<h2><span class="mw-headline" id="Navigation_etc.">Navigation etc.</span></h2>
''';

/// A made-up page that only points at works sharing its name.
const imslpPointerHtml = '''
<p>This title can refer to two works:</p>
<ul><li><a href="/wiki/Song_Cycle,_Op.3_(Doe,_Jane)" title="Song Cycle, Op.3 (Doe, Jane)">Song Cycle</a></li>
<li><a href="/wiki/Category:Doe,_Jane" title="Category:Doe, Jane">Jane Doe</a></li>
<li><a href="/wiki/Evening_Song_(Doe,_Jane)" title="Evening Song (Doe, Jane)">a song</a></li></ul>
''';
