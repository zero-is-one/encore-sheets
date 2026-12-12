// The guide's version picker, shared by the latest guide and every frozen
// version. The list of versions comes from versions.js, so a frozen page
// still offers the versions released after it.
(function () {
  var body = document.body;
  var versions = window.GUIDE_VERSIONS || [];
  var current = body.dataset.guideVersion; // "latest" or "1.2"
  var dir = body.dataset.guideDir; // the guide folder, from this page

  var select = document.querySelector('.guide-version select');
  if (select && versions.length) {
    var choices = [['latest', 'Latest']].concat(
      versions.map(function (v) { return [v, 'Version ' + v]; })
    );
    choices.forEach(function (choice) {
      var option = new Option(choice[1], choice[0]);
      option.selected = choice[0] === current;
      select.add(option);
    });
    select.addEventListener('change', function () {
      var v = select.value;
      location.href = dir + (v === 'latest' ? '' : v + '/') + location.hash;
    });
    select.hidden = false;
    // The select names the version now; drop the static label text.
    select.parentNode.firstChild.textContent = '';
  }

  // A frozen version with a newer one after it points to the latest guide.
  if (current !== 'latest' && versions[0] && versions[0] !== current) {
    var notice = document.querySelector('.guide-old');
    if (notice) notice.hidden = false;
  }
})();
