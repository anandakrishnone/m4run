use std::collections::BTreeMap;
use std::fs;
use std::path::{Path, PathBuf};

#[derive(Debug, Clone)]
pub struct GameProfile {
    pub appid: String,
    pub name: String,
    pub engine: String,
    pub graphics_api: String,
    pub preferred_backend: String,
    pub sync: String,
    pub direct_launch: bool,
    pub exe_rel_path: String,
    pub install_dir_name: String,
    pub target_fps: u32,
    pub internal_res: String,
    pub metalfx_scale: f32,
    pub ignore_barriers: bool,
    pub uncap_displaysync: bool,
    pub triple_buffer: bool,
    pub config_preset: String,
    pub launch_args: Vec<String>,
    pub extra_env: BTreeMap<String, String>,
    pub ue_engine_ini: BTreeMap<String, String>,
    pub ue_config_subpath: Option<String>,
    pub status: String,
}

impl GameProfile {
    pub fn load_or_default(profiles_dir: &Path, appid: &str) -> Self {
        let p = profiles_dir.join(format!("{}.toml", appid));
        if p.exists() {
            if let Ok(content) = fs::read_to_string(&p) {
                return Self::parse_toml(appid, &content);
            }
        }
        Self::default_for(appid)
    }

    pub fn default_for(appid: &str) -> Self {
        match appid {
            "1426210" => GameProfile {
                appid: "1426210".into(),
                name: "It Takes Two".into(),
                engine: "Unreal Engine 4".into(),
                graphics_api: "DX12".into(),
                preferred_backend: "metal4".into(),
                sync: "esync".into(),
                direct_launch: true,
                exe_rel_path: "Nuts/Binaries/Win64/ItTakesTwo.exe".into(),
                install_dir_name: "ItTakesTwo".into(),
                target_fps: 60,
                internal_res: "1920x1080".into(),
                metalfx_scale: 1.0,
                ignore_barriers: false,
                uncap_displaysync: true,
                triple_buffer: true,
                config_preset: "ue4".into(),
                launch_args: vec!["-dx12".into()],
                extra_env: BTreeMap::new(),
                ue_engine_ini: BTreeMap::new(),
                ue_config_subpath: Some(
                    "AppData/Local/ItTakesTwo/Saved/Config/WindowsNoEditor/GameUserSettings.ini"
                        .into(),
                ),
                status: "testing".into(),
            },
            _ => GameProfile {
                appid: appid.into(),
                name: format!("Steam App {}", appid),
                engine: "Unknown".into(),
                graphics_api: "DX11".into(),
                preferred_backend: "dxmt".into(),
                sync: "msync".into(),
                direct_launch: true,
                exe_rel_path: String::new(),
                install_dir_name: String::new(),
                target_fps: 60,
                internal_res: "1920x1080".into(),
                metalfx_scale: 1.0,
                ignore_barriers: false,
                uncap_displaysync: false,
                triple_buffer: true,
                config_preset: "none".into(),
                launch_args: vec![],
                extra_env: BTreeMap::new(),
                ue_engine_ini: BTreeMap::new(),
                ue_config_subpath: None,
                status: "draft".into(),
            },
        }
    }

    pub fn parse_toml(appid: &str, text: &str) -> Self {
        let mut prof = Self::default_for(appid);
        let mut section = String::new();
        for raw in text.lines() {
            let line = raw.trim();
            if line.is_empty() || line.starts_with('#') {
                continue;
            }
            if line.starts_with('[') && line.ends_with(']') {
                section = line[1..line.len() - 1].trim().to_string();
                continue;
            }
            if let Some((k, v)) = line.split_once('=') {
                let key = k.trim();
                let raw_val = strip_inline_comment(v.trim());
                let val = raw_val.trim_matches('"').to_string();

                if section == "env" {
                    prof.extra_env.insert(key.to_string(), val);
                    continue;
                }
                if section == "ue_engine_ini" {
                    prof.ue_engine_ini.insert(key.to_string(), val);
                    continue;
                }
                match key {
                    "name" => prof.name = val,
                    "engine" => prof.engine = val,
                    "graphics_api" => prof.graphics_api = val,
                    "preferred_backend" => prof.preferred_backend = val.to_lowercase(),
                    "sync" => prof.sync = val.to_lowercase(),
                    "direct_launch" => prof.direct_launch = val.eq_ignore_ascii_case("true"),
                    "exe_rel_path" => prof.exe_rel_path = val,
                    "install_dir_name" => prof.install_dir_name = val,
                    "target_fps" => {
                        if let Ok(n) = val.parse::<u32>() {
                            prof.target_fps = n;
                        }
                    }
                    "internal_res" => prof.internal_res = val,
                    "metalfx_scale" => {
                        if let Ok(f) = val.parse::<f32>() {
                            prof.metalfx_scale = f;
                        }
                    }
                    "ignore_barriers" => prof.ignore_barriers = val.eq_ignore_ascii_case("true"),
                    "uncap_displaysync" => {
                        prof.uncap_displaysync = val.eq_ignore_ascii_case("true")
                    }
                    "triple_buffer" => prof.triple_buffer = val.eq_ignore_ascii_case("true"),
                    "config_preset" => prof.config_preset = val.to_lowercase(),
                    "status" => prof.status = val.to_lowercase(),
                    "ue_config_subpath" => {
                        if !val.is_empty() {
                            prof.ue_config_subpath = Some(val);
                        }
                    }
                    "launch_args" => {
                        let inner = raw_val.trim().trim_start_matches('[').trim_end_matches(']');
                        prof.launch_args = inner
                            .split(',')
                            .map(|s| s.trim().trim_matches('"').to_string())
                            .filter(|s| !s.is_empty())
                            .collect();
                    }
                    _ => {}
                }
            }
        }
        prof
    }

    pub fn validate(&self) -> Vec<String> {
        let mut errs = Vec::new();
        if self.appid.is_empty() || !self.appid.chars().all(|c| c.is_ascii_digit()) {
            errs.push(format!("Invalid numeric Steam AppID '{}'", self.appid));
        }
        if self.name.trim().is_empty() {
            errs.push("Missing 'name'".into());
        }
        if !matches!(
            self.preferred_backend.as_str(),
            "raw" | "dxmt" | "tuned" | "metal4"
        ) {
            errs.push(format!(
                "Invalid preferred_backend '{}' (expected: raw | dxmt | tuned | metal4)",
                self.preferred_backend
            ));
        }
        if !matches!(self.sync.as_str(), "msync" | "esync" | "none") {
            errs.push(format!(
                "Invalid sync '{}' (expected: msync | esync | none)",
                self.sync
            ));
        }
        if self.direct_launch && self.exe_rel_path.trim().is_empty() {
            errs.push("direct_launch = true requires a non-empty exe_rel_path".into());
        }
        if self.target_fps < 24 || self.target_fps > 240 {
            errs.push(format!(
                "target_fps {} out of valid range 24..=240",
                self.target_fps
            ));
        }
        let valid_res = self
            .internal_res
            .split_once('x')
            .and_then(|(w, h)| Some((w.parse::<u32>().ok()?, h.parse::<u32>().ok()?)))
            .map(|(w, h)| (640..=7680).contains(&w) && (360..=4320).contains(&h))
            .unwrap_or(false);
        if !valid_res {
            errs.push(format!(
                "Invalid internal_res '{}' (expected WxH, e.g. 1920x1080)",
                self.internal_res
            ));
        }
        if self.metalfx_scale < 1.0 || self.metalfx_scale > 3.0 {
            errs.push(format!(
                "metalfx_scale {:.2} out of valid range 1.0..=3.0",
                self.metalfx_scale
            ));
        }
        errs
    }

    pub fn game_dir(&self, shared_steamapps: &Path) -> Option<PathBuf> {
        let common = shared_steamapps.join("common");
        if !self.install_dir_name.is_empty() {
            let exact = common.join(&self.install_dir_name);
            if exact.exists() {
                return Some(exact);
            }
        }
        let manifest = shared_steamapps.join(format!("appmanifest_{}.acf", self.appid));
        if let Ok(txt) = fs::read_to_string(&manifest) {
            for line in txt.lines() {
                if line.contains("\"installdir\"") {
                    let parts: Vec<&str> = line.split('"').collect();
                    if parts.len() >= 4 {
                        let cand = common.join(parts[3]);
                        if cand.exists() {
                            return Some(cand);
                        }
                    }
                }
            }
        }
        None
    }
}

fn strip_inline_comment(s: &str) -> &str {
    let mut in_quotes = false;
    for (i, ch) in s.char_indices() {
        if ch == '"' {
            in_quotes = !in_quotes;
        } else if ch == '#' && !in_quotes {
            return s[..i].trim();
        }
    }
    s
}

pub fn list_all_profiles(profiles_dir: &Path) -> Vec<GameProfile> {
    let mut out = Vec::new();
    let entries = match fs::read_dir(profiles_dir) {
        Ok(e) => e,
        Err(_) => return out,
    };
    for e in entries.flatten() {
        let p = e.path();
        if p.extension().and_then(|s| s.to_str()) != Some("toml") {
            continue;
        }
        let stem = match p.file_stem().and_then(|s| s.to_str()) {
            Some(s) if s.chars().all(|c| c.is_ascii_digit()) => s,
            _ => continue,
        };
        if let Ok(txt) = fs::read_to_string(&p) {
            out.push(GameProfile::parse_toml(stem, &txt));
        }
    }
    out.sort_by(|a, b| a.appid.cmp(&b.appid));
    out
}

pub fn scaffold_profile(
    profiles_dir: &Path,
    appid: &str,
    name: Option<&str>,
    engine: Option<&str>,
    backend: Option<&str>,
) -> Result<PathBuf, String> {
    if !appid.chars().all(|c| c.is_ascii_digit()) || appid.is_empty() {
        return Err(format!("AppID '{}' must be numeric.", appid));
    }
    fs::create_dir_all(profiles_dir).map_err(|e| e.to_string())?;
    let path = profiles_dir.join(format!("{}.toml", appid));
    if path.exists() {
        return Err(format!("Profile already exists: {}", path.display()));
    }
    let game_name = name.unwrap_or("Game Title");
    let eng = engine.unwrap_or("Unreal Engine 4");
    let back = backend.unwrap_or("dxmt");
    let sync = if back == "dxmt" { "msync" } else { "esync" };
    let api = if back == "metal4" { "DX12" } else { "DX11" };
    let content = format!(
        "# m4run Game Profile: {game_name} (Steam AppID {appid})\n\
         # Validate with: m4run profile validate {appid}\n\n\
         name = \"{game_name}\"\n\
         engine = \"{eng}\"\n\
         graphics_api = \"{api}\"\n\
         preferred_backend = \"{back}\"\n\
         sync = \"{sync}\"\n\
         direct_launch = true\n\
         install_dir_name = \"GameFolderName\"\n\
         exe_rel_path = \"Game.exe\"\n\
         target_fps = 60\n\
         internal_res = \"1920x1080\"\n\
         metalfx_scale = 1.0\n\
         ignore_barriers = false\n\
         uncap_displaysync = true\n\
         triple_buffer = true\n\
         config_preset = \"none\"\n\
         launch_args = []\n\
         status = \"draft\"\n\
         # ue_config_subpath = \"AppData/Local/GameName/Saved/Config/WindowsNoEditor/GameUserSettings.ini\"\n\n\
         [env]\n\
         DXMT_ENABLE_NVEXT = \"0\"\n\n\
         [ue_engine_ini]\n\
         # r.Streaming.PoolSize = \"2048\"\n\
         # r.FinishCurrentFrame = \"0\"\n"
    );
    fs::write(&path, content).map_err(|e| e.to_string())?;
    Ok(path)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_full_profile_and_validates() {
        let toml = r#"
name = "It Takes Two"
engine = "Unreal Engine 4"
graphics_api = "DX12"
preferred_backend = "metal4"
sync = "esync"
direct_launch = true
install_dir_name = "ItTakesTwo"
exe_rel_path = "Nuts/Binaries/Win64/ItTakesTwo.exe"
target_fps = 60
internal_res = "1920x1080"
metalfx_scale = 1.0
ignore_barriers = false
uncap_displaysync = true
triple_buffer = true
config_preset = "ue4"
launch_args = ["-dx12"]
status = "testing"

[env]
DXMT_ENABLE_NVEXT = "0"

[ue_engine_ini]
r.Streaming.PoolSize = "2048"
r.FinishCurrentFrame = "0"
"#;
        let p = GameProfile::parse_toml("1426210", toml);
        assert!(p.validate().is_empty(), "Errors: {:?}", p.validate());
        assert_eq!(p.preferred_backend, "metal4");
        assert_eq!(p.launch_args, vec!["-dx12"]);
        assert_eq!(
            p.ue_engine_ini.get("r.Streaming.PoolSize").map(String::as_str),
            Some("2048")
        );
    }

    #[test]
    fn catches_invalid_profile_values() {
        let bad = GameProfile::parse_toml(
            "abc",
            "preferred_backend = \"vulkan\"\ntarget_fps = 999\ninternal_res = \"bad\"\n",
        );
        let errs = bad.validate();
        assert!(errs.len() >= 3, "Expected >=3 errors, got {:?}", errs);
    }
}
