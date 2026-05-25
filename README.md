# claude-statusline

A custom [Claude Code](https://claude.com/claude-code) status line that shows your current folder, the active model, a context-window usage bar, and your Claude plan usage limits (5-hour and 7-day), all color-coded.

![claude-statusline screenshot](statusline.png)

## What it shows

- **Folder** (`folder-icon`) the leaf folder of your working directory.
- **Model** (`star`) the active model's display name.
- **Context** a 10-cell bar of context-window usage. Green under 50%, yellow 50 to 70%, red above 70%.
- **5h / 7d** your Claude plan usage over the rolling 5-hour and 7-day windows. Green under 50%, yellow 50 to 80%, red above 80%.

## Requirements

- A POSIX `bash` (on Windows, the Git for Windows bash works fine).
- [`jq`](https://jqlang.github.io/jq/)
- `curl`
- Claude Code, which supplies the status-line JSON on stdin and your OAuth credentials.

## Installation

1. Copy `statusline-command.sh` somewhere stable, for example `~/.claude/statusline-command.sh`.
2. Point Claude Code at it by adding a `statusLine` block to your settings (`~/.claude/settings.json` for every project, or a project `.claude/settings.json` to override it locally):

   ```json
   {
     "statusLine": {
       "type": "command",
       "command": "bash \"/absolute/path/to/statusline-command.sh\""
     }
   }
   ```

3. Start or redraw Claude Code. The status line renders at the bottom of the window and updates on every render.

## How the plan-usage bars work

The 5h/7d figures come from Anthropic's usage endpoint. The script:

1. Reads your OAuth token from `~/.claude/.credentials.json` (`claudeAiOauth.accessToken`), the same token Claude Code already uses.
2. GETs `https://api.anthropic.com/api/oauth/usage` and reads `five_hour.utilization` and `seven_day.utilization` (each 0 to 100).
3. Caches the two numbers in `~/.claude/.usage-cache.json` and refetches only when that cache is older than 60 seconds, so the network is hit at most once a minute rather than on every render.

If a fetch fails, the last good values are kept; before the first successful fetch the bars show `--%`.

## Security

The token is read from your local credentials file at runtime and sent only in the `Authorization` header of the request to Anthropic's own usage endpoint. Nothing secret is committed to this repository, and the cache file holds only the two usage percentages.

## Customization

- **Thresholds**: edit the `colored_bar` calls at the bottom of the script. `colored_bar "$PCT" 50 70` is the context bar and `colored_bar "$pct" 50 80` is each usage bar; the two numbers are the yellow and red cut-offs.
- **Bar width**: change the `* 10 / 100` math inside `colored_bar`.
- **Refresh interval**: change `TTL=60`.

## License

MIT, see [LICENSE](LICENSE).
