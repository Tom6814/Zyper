use std::env;
use std::fs;
use std::path::{Path, PathBuf};

const DOWNLOADS: [(&str, &str, &str); 2] = [
    (
        "https://cdn.jsdelivr.net/npm/breeze-plugin-jm-comic@0.1.4/dist/breeze-plugin-jm-comic.bundle.cjs",
        "JmComic.bundle.cjs",
        "2a755407ef27269c142516fd35e26fad9302e6ccd40ff71e47c8fbd4b0c85c20",
    ),
    (
        "https://cdn.jsdelivr.net/npm/breeze-plugin-bika-comic@0.1.5/dist/breeze-plugin-bika-comic.bundle.cjs",
        "bikaComic.bundle.cjs",
        "48f33b8825a92d5e8dd8879fd32045e4687afb3eed4003ac365bb588fc239b34",
    ),
];

fn main() {
    println!("cargo:rerun-if-env-changed=FORCE_PLUGIN_DOWNLOAD");

    let manifest_dir = PathBuf::from(
        env::var("CARGO_MANIFEST_DIR").expect("CARGO_MANIFEST_DIR must be available"),
    );
    let assets_dir = manifest_dir.join("assets");

    fs::create_dir_all(&assets_dir)
        .unwrap_or_else(|err| panic!("failed to create assets dir {:?}: {err}", assets_dir));

    for (url, file_name, sha256) in DOWNLOADS {
        download_to_file(url, &assets_dir.join(file_name), sha256);
    }
}

fn download_to_file(url: &str, destination: &Path, expected_sha256: &str) {
    let resolved_url = to_raw_github_url(url);
    let response = ureq::get(&resolved_url)
        .call()
        .unwrap_or_else(|err| panic!("failed to download {resolved_url}: {err}"));

    let mut reader = response.into_reader();
    let mut bytes = Vec::new();
    std::io::copy(&mut reader, &mut bytes)
        .unwrap_or_else(|err| panic!("failed to read response from {resolved_url}: {err}"));

    use sha2::Digest as _;
    let actual_sha256 = format!("{:x}", sha2::Sha256::digest(&bytes));
    if actual_sha256 != expected_sha256 {
        panic!(
            "plugin bundle checksum mismatch for {resolved_url}: expected {expected_sha256}, got {actual_sha256}"
        );
    }

    fs::write(destination, bytes)
        .unwrap_or_else(|err| panic!("failed to write {:?}: {err}", destination));
}

fn to_raw_github_url(url: &str) -> String {
    if let Some(path) = url.strip_prefix("https://github.com/") {
        let mut parts = path.splitn(4, '/');
        if let (Some(owner), Some(repo), Some("blob"), Some(rest)) =
            (parts.next(), parts.next(), parts.next(), parts.next())
        {
            return format!("https://raw.githubusercontent.com/{owner}/{repo}/{rest}");
        }
    }

    url.to_owned()
}
