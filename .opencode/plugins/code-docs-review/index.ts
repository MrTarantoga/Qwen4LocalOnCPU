import { Plugin, Skill } from "@opencode/plugin"
import { readFileSync } from "node:fs"
import { join, dirname } from "node:path"
import { fileURLToPath } from "node:url"

const __dirname = dirname(fileURLToPath(import.meta.url))

export default Plugin.define({
  id: "code-docs-review",

  async setup(ctx) {
    const skillDir = __dirname
    const scriptsDir = join(skillDir, "scripts")

    // --- Register the skill ---
    const skillContent = readFileSync(join(skillDir, "skill.md"), "utf-8")

    await ctx.skill.transform((editor) => {
      editor.add({
        id: Skill.ID.make("code-docs-review"),
        name: Skill.Name.make("Code Docs Review"),
        description:
          "Reviews code, documentation and comments of a repository together and fixes what it finds. Use whenever the user asks to rework, clean up, tidy or review code, asks whether comments or docs still describe the code, or asks about dead code, wrong references or doc consistency.",
        path: Skill.Info.fields.path.make(join(skillDir, "skill.md")),
        content: skillContent,
      })
    })

    // --- Register the commit-gate hook ---
    // Intercept shell tool calls that contain `git commit` and block them
    // unless the review marker matches the current working tree.
    const requireReviewScript = join(scriptsDir, "require_review.sh")

    await ctx.session.hook("tool.use", async (event) => {
      // Only intercept bash/shell tool calls
      if (event.toolName !== "bash" && event.toolName !== "shell") return

      const command = event.toolInput?.command ?? ""

      // Quick check: does this look like a git commit?
      if (!/\bgit\s+(-[cC]\s+\S+\s+|--[\w-]+\s+)*commit(\s|$)/.test(command)) return

      try {
        const proc = Bun.spawn(
          ["bash", requireReviewScript],
          {
            stdin: new Response(
              JSON.stringify({
                tool_input: { command },
                cwd: event.cwd ?? ctx.location.directory,
              })
            ),
            stdout: "pipe",
            stderr: "pipe",
          }
        )

        const exitCode = await proc.exited

        if (exitCode === 2) {
          const stderr = await new Response(proc.stderr).text()
          throw new Error(stderr || "Commit blocked: run code-docs-review first.")
        }
      } catch (err) {
        // Re-throw blocking errors, ignore script failures (non-gate issues)
        if (err instanceof Error && err.message.includes("Commit blocked")) {
          throw err
        }
      }
    })
  },
})