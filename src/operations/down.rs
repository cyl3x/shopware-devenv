use crate::app::devenv_processes;
use crate::{devenv, Command};

pub fn main() -> anyhow::Result<String> {
    if devenv_processes()?.is_none() {
        anyhow::bail!("Devenv service is not running")
    }

    devenv!["processes", "down"].await_success()?;

    Ok(String::new())
}
