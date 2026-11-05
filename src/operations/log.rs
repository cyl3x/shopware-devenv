use colored::Colorize;

use crate::app::devenv_processes;
use crate::{devenv, Command, OrFail};

pub fn main(process: Option<&str>, lines: usize) -> anyhow::Result<String> {
    let mut processes = devenv_processes()?.or_error("Devenv service is not running")?;

    if let Some(process) = process {
        if !processes.iter().any(|p| p == process) {
            anyhow::bail!("Unknown process '{process}', available: {}", processes.join(", "));
        }

        processes = vec![process.to_owned()];
    }

    let width = processes.iter().map(String::len).max().unwrap_or(0) + 2;
    let lines = lines.to_string();

    for process in &processes {
        let output = devenv!["processes", "logs", process, "--lines", &lines].await_output();

        if !output.status.success() {
            anyhow::bail!(
                "Could not read logs of '{process}'\n   Reason: {}",
                String::from_utf8_lossy(&output.stderr).trim()
            );
        }

        let prefix = format!("{:<width$}", format!("[{process}]")).cyan();

        for line in String::from_utf8_lossy(&output.stdout).lines() {
            // Skip devenv's `==> stdout <==` / `==> stderr <==` section headers
            if line.starts_with("==> ") && line.ends_with(" <==") {
                continue;
            }

            println!("{prefix} {line}");
        }
    }

    Ok(String::new())
}
