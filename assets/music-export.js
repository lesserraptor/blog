(function () {
  var dataElement = document.getElementById("music-export-data");
  if (!dataElement) return;

  var entries = [];
  try {
    entries = JSON.parse(dataElement.textContent || "[]");
  } catch (error) {
    return;
  }
  if (!Array.isArray(entries)) return;

  var fromInput = document.getElementById("music-export-from");
  var toInput = document.getElementById("music-export-to");
  var downloadButton = document.getElementById("music-export-download");
  var statusElement = document.getElementById("music-export-status");
  if (!fromInput || !toInput || !downloadButton) return;

  function setStatus(message) {
    if (statusElement) statusElement.textContent = message;
  }

  var dates = entries.map(function (entry) { return entry.date; }).filter(Boolean).sort();
  if (dates.length > 0) {
    var earliest = dates[0];
    var latest = dates[dates.length - 1];
    [fromInput, toInput].forEach(function (input) {
      input.min = earliest;
      input.max = latest;
    });
    if (!fromInput.value) fromInput.value = earliest;
    if (!toInput.value) toInput.value = latest;
  }

  downloadButton.addEventListener("click", function () {
    var from = fromInput.value;
    var to = toInput.value;
    if (!from || !to) {
      setStatus("Choose a start and end date.");
      return;
    }
    if (from > to) {
      setStatus("Start date must be before or equal to end date.");
      return;
    }

    var selected = entries.filter(function (entry) {
      return entry.date && entry.date >= from && entry.date <= to;
    });
    var lines = selected.map(function (entry) {
      var title = (entry.title || "").trim();
      var artist = (entry.artist || "").trim();
      return artist ? title + " - " + artist : title;
    }).filter(function (line) { return line.length > 0; });

    if (lines.length === 0) {
      setStatus("No music entries in that date range.");
      return;
    }

    var blob = new Blob([lines.join("\n") + "\n"], { type: "text/plain;charset=utf-8" });
    var url = URL.createObjectURL(blob);
    var link = document.createElement("a");
    link.href = url;
    link.download = "music-" + from + "-to-" + to + ".txt";
    document.body.appendChild(link);
    link.click();
    link.remove();
    setTimeout(function () { URL.revokeObjectURL(url); }, 0);
    setStatus("Downloaded " + lines.length + " " + (lines.length === 1 ? "title" : "titles") + ".");
  });
})();
