// Conecta los botones de descarga con los instaladores reales.
// 1) Lee config.json (valores manuales).
// 2) Busca instaladores en /downloads/ del propio servidor (volumen de Docker).
//    El archivo más reciente de cada tipo gana; la versión sale del nombre,
//    p. ej. MyPets-1.0.5.apk.
// 3) Si config.json tiene github_repo (repo público), usa su último Release.
// Las plataformas sin instalador quedan como "Próximamente".

const EXTENSIONS = { android: ".apk", windows: ".exe", mac: ".dmg" };

function formatSize(bytes) {
  return bytes >= 1e9 ? (bytes / 1e9).toFixed(1) + " GB" : Math.round(bytes / 1e6) + " MB";
}

async function loadConfig() {
  try {
    const res = await fetch("config.json", { cache: "no-store" });
    return await res.json();
  } catch {
    return { downloads: {} };
  }
}

async function loadLatestRelease(repo) {
  if (!repo) return null;
  try {
    const res = await fetch(`https://api.github.com/repos/${repo}/releases/latest`);
    return res.ok ? await res.json() : null;
  } catch {
    return null;
  }
}

async function loadServerFiles() {
  try {
    const res = await fetch("downloads/", { cache: "no-store" });
    return res.ok ? await res.json() : [];
  } catch {
    return [];
  }
}

function applyServerFiles(config, files) {
  for (const [platform, ext] of Object.entries(EXTENSIONS)) {
    const file = files
      .filter((f) => f.type === "file" && f.name.toLowerCase().endsWith(ext))
      .sort((a, b) => new Date(b.mtime) - new Date(a.mtime))[0];
    if (!file) continue;
    config.downloads[platform] = {
      ...config.downloads[platform],
      url: "downloads/" + encodeURIComponent(file.name),
      size: formatSize(file.size),
    };
    const version = file.name.match(/(\d+\.\d+(?:\.\d+)?)/);
    if (version && platform === "android") config.version = version[1];
  }
}

function applyRelease(config, release) {
  if (!release) return;
  config.version = release.tag_name.replace(/^v/i, "");
  for (const [platform, ext] of Object.entries(EXTENSIONS)) {
    const asset = release.assets.find((a) => a.name.toLowerCase().endsWith(ext));
    if (!asset) continue;
    config.downloads[platform] = {
      ...config.downloads[platform],
      url: asset.browser_download_url,
      size: formatSize(asset.size),
    };
  }
}

function render(config) {
  document.querySelectorAll("[data-version]").forEach((el) => (el.textContent = config.version));

  document.querySelectorAll("[data-size]").forEach((el) => {
    const info = config.downloads[el.dataset.size];
    if (info?.size) el.textContent = info.size;
  });

  document.querySelectorAll("[data-download]").forEach((el) => {
    const info = config.downloads[el.dataset.download];
    if (info?.url) {
      el.href = info.url;
      if (el.dataset.download !== "ios") el.setAttribute("download", "");
      else el.target = "_blank";
    } else {
      el.removeAttribute("href");
      el.classList.add("opacity-50", "pointer-events-none");
      const label = el.querySelector("[data-label]");
      if (label) label.textContent = "Próximamente";
    }
  });
}

function setupTrailer(url) {
  const modal = document.getElementById("trailer-modal");
  const frame = document.getElementById("trailer-frame");
  document.getElementById("trailer-btn").addEventListener("click", () => {
    if (!url) {
      alert("¡El tráiler oficial llegará muy pronto!");
      return;
    }
    frame.src = url;
    modal.classList.remove("hidden");
  });
  const close = () => {
    frame.src = "";
    modal.classList.add("hidden");
  };
  document.querySelectorAll("[data-trailer-close]").forEach((b) => b.addEventListener("click", close));
  modal.addEventListener("click", (e) => e.target === modal && close());
}

// Pequeña animación "háptica" en botones.
document.querySelectorAll('button, a[href^="#"], a[data-download]').forEach((btn) => {
  btn.addEventListener("click", () => {
    btn.style.transform = "scale(0.96)";
    setTimeout(() => (btn.style.transform = ""), 150);
  });
});

(async () => {
  const config = await loadConfig();
  applyServerFiles(config, await loadServerFiles());
  applyRelease(config, await loadLatestRelease(config.github_repo));
  render(config);
  setupTrailer(config.trailer_url);
})();
