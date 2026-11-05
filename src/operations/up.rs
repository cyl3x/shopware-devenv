use crate::app::devenv_processes;
use crate::{devenv, Command};

pub fn main() -> anyhow::Result<String> {
    if devenv_processes()?.is_some() {
        anyhow::bail!("Devenv service is already running")
    }

    devenv!["processes", "up", "--detach", "--strict-ports"].await_success()?;

    Ok(String::new())
}
