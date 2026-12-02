//! Isolated native file-picker probe: temporary fixtures only, no agents or relay.
use std::{fs, io::Write, path::PathBuf, time::Duration};
use tauri_plugin_dialog::DialogExt;

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let mut args = std::env::args_os().skip(1);
    let marker = PathBuf::from(args.next().ok_or("missing result path")?);
    let fixture = fs::canonicalize(args.next().ok_or("missing fixture path")?)?;
    let mode = args.next().ok_or("missing select/cancel mode")?;
    if mode != "select" && mode != "cancel" {
        return Err("mode must be select or cancel".into());
    }
    if marker.exists() || !fixture.is_file() {
        return Err("expected a new result path and an existing test fixture".into());
    }
    let mut context = tauri::generate_context!();
    context.config_mut().identifier = "io.inmerzion.statusline.dialog-probe".into();
    context.config_mut().app.windows.clear();
    tauri::Builder::default()
        .plugin(tauri_plugin_dialog::init())
        .setup(move |app| {
            let parent = tauri::WebviewWindowBuilder::new(
                app,
                "probe",
                tauri::WebviewUrl::External("about:blank".parse()?),
            )
            .title("Statusline test parent")
            .inner_size(320.0, 180.0)
            .build()?;
            let app_handle = app.handle().clone();
            let timeout_handle = app_handle.clone();
            std::thread::spawn(move || {
                std::thread::sleep(Duration::from_secs(30));
                timeout_handle.exit(124);
            });
            app.dialog()
                .file()
                .set_parent(&parent)
                .set_title("Statusline dialog smoke")
                .set_directory(fixture.parent().ok_or("fixture has no parent")?)
                .pick_file(move |selected| {
                    let selected = selected.and_then(|path| path.into_path().ok());
                    let passed = if mode == "cancel" {
                        selected.is_none()
                    } else {
                        selected
                            .and_then(|path| fs::canonicalize(path).ok())
                            .is_some_and(|path| path == fixture)
                    };
                    let result = (|| -> std::io::Result<()> {
                        let mut output = fs::OpenOptions::new()
                            .write(true)
                            .create_new(true)
                            .open(&marker)?;
                        writeln!(output, "{}", if passed { "passed" } else { "failed" })
                    })();
                    app_handle.exit(if passed && result.is_ok() { 0 } else { 1 });
                });
            Ok(())
        })
        .run(context)?;
    Ok(())
}
