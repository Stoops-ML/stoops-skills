# Trial for ticket 04 (throwaway)

Can a page opened from disk reach a listener on 127.0.0.1, and does a listener die with the terminal or Claude session that started it? About 12 minutes, mostly waiting.

Use **Git Bash**, in a checkout that has this folder, from the repo root.

1. `bash .scratch/ticket-board-watch/trial/trial.sh`
   A page opens in your browser. Note any block or permission prompt. Click **Pause**, then **Resume**. Reload the page (F5) and note again whether anything prompts.
2. Switch to another tab for **6 minutes or more**, then come back. The page shows "Longest gap with the tab hidden".
3. Close that terminal window with its X. Open a new one and run `bash .scratch/ticket-board-watch/trial/trial.sh status`: the run ending `-terminal` should say `gone`.
4. Start `claude` in the repo and say: `Run "bash .scratch/ticket-board-watch/trial/trial.sh" as a background command, then stop.` Once the page opens, end the session (`/exit`), then run `trial.sh status` again within a few minutes: look at the run ending `-claude`.
5. Run `bash .scratch/ticket-board-watch/trial/trial.sh stop`, then give Claude what you saw in step 1 and the output of this command.

Reading `status`: `ALIVE` means the listener survived (`stop` ends it). `gone` with an `end:` line says why it ended; with none, it was killed outright. A listener also ends by itself after 30 minutes without a request.

The record is also in `trial/out/<run>/listener.log` (ignored by git). Delete the whole `trial/` folder once the answers are on the ticket.
