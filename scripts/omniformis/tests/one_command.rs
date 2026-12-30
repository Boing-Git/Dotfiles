//! `omniformis` and scripts/dotfiles together: everything is reached from both, and neither sends a
//! command back and forth.
use std::path::Path;
use std::process::{Command, Output};

const PROGRAM: &str = env!("CARGO_BIN_EXE_omniformis");

fn run(program: &str, checkout: &str, args: &[&str]) -> Output {
    let path = format!("{}:{}", Path::new(PROGRAM).parent().unwrap().display(), std::env::var("PATH").unwrap());
    Command::new("timeout").arg("20").arg(program).args(args)
        .env("PATH", path).env("OMNIFORMIS_DOTFILES", checkout).env_remove("OMNIFORMIS_FRONT").env_remove("CLICOLOR_FORCE")
        .output().unwrap()
}

fn said(o: &Output) -> String {
    String::from_utf8_lossy(&o.stdout).to_string() + &String::from_utf8_lossy(&o.stderr)
}

#[test]
fn both_names_do_the_same() {
    let repo = concat!(env!("CARGO_MANIFEST_DIR"), "/../..");
    let old_name = format!("{repo}/scripts/dotfiles");
    for args in [&[][..], &["--help"], &["help", "shell"], &["help", "hypr"], &["hypr", "--help"], &["credits"],
                 &["omniformis", "credits"], &["omniformis", "--help"], &["shell", "--help"], &["pubish"], &["hypr", "nope"]] {
        let (new, old) = (run(PROGRAM, repo, args), run(&old_name, repo, args));
        assert_eq!((new.status.code(), said(&new)), (old.status.code(), said(&old)), "{args:?}");
        assert_ne!(new.status.code(), Some(124), "{args:?} never ended");
    }
    assert!(said(&run(PROGRAM, repo, &[])).contains("omniformis settings [PAGE]"));
    assert!(said(&run(PROGRAM, repo, &["pubish"])).contains("Did you mean publish?"));
    assert!(said(&run(&old_name, repo, &["omniformis", "no-such-command"])).contains("unrecognized subcommand"));
}

#[test]
fn works_without_a_checkout() {
    let out = run(PROGRAM, "/nonexistent", &["--help"]);
    assert!(out.status.success() && said(&out).contains("Usage: omniformis"), "{}", said(&out));
    assert_eq!(run(PROGRAM, "/nonexistent", &["settings"]).status.code(), Some(2));
}
