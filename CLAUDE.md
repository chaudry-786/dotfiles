# Notes for Claude

## This is a public repo

Anyone can read it, so nothing sensitive may be committed. Before staging or committing, check every hunk for:

- secrets: tokens, API keys, passwords, private keys, credentials of any kind
- personal details: email addresses, phone numbers, home paths beyond `~`
- work details: employer or client names, internal hostnames, AWS accounts or buckets, company tooling
- machine-specific config that only works on one computer (absolute paths to binaries, local credential helpers)

If something like that is needed, keep it out of the repo (for example in an untracked local file that the tracked config sources) and say so, instead of committing it.

Personal Claude Code settings (`~/.claude/settings.json`, agents, memory) stay out of this repo. General Claude scripts, like the status line and hooks, go in `claude/`, and `~/.claude` links to them.
