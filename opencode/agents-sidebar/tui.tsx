import { Plugin, usePlugin } from "@opencode/plugin/tui"
import { MouseButton } from "@opentui/core"
import { createMemo, For } from "solid-js"

function AgentsSidebar(props: { sessionID: string }) {
  const context = usePlugin()
  const { data, ui } = context
  const theme = () => context.theme
  const agents = createMemo(() => {
    const rootID = props.sessionID
    const rows = new Map<string, { title?: string; agent?: string }>()

    for (const id of data.session.family(rootID)) {
      if (id !== rootID && data.session.status(id) === "running") {
        rows.set(id, {})
      }
    }

    // A background subagent can stay active between runs of its child session.
    for (const job of data.job.list(rootID)) {
      if (job.kind === "subagent" && job.status === "running") {
        rows.set(job.childSessionID, { title: job.description, agent: job.agent })
      }
    }

    return Array.from(rows, ([id, job]) => {
      const session = data.session.get(id)
      const waiting = Boolean(data.session.permission.list(id)?.length || data.session.form.list(id)?.length)
      return {
        id,
        title: job.title || session?.title || "Subagent",
        agent: session?.agent || job.agent,
        model: session?.model?.id,
        waiting,
      }
    })
  })

  return (
    <box flexDirection="column">
      <text fg={theme().text.base}>
        <b>Agents</b>
      </text>
      <For each={agents()} fallback={<text fg={theme().text.muted}>No agents running.</text>}>
        {(agent) => (
          <box
            flexDirection="column"
            onMouseUp={(event) => {
              if (event.button === MouseButton.LEFT) {
                ui.router.navigate({ type: "session", sessionID: agent.id })
              }
            }}
          >
            <box flexDirection="row" gap={1} minWidth={0}>
              <text fg={agent.waiting ? theme().text.feedback.warning.base : theme().text.feedback.success.base}>
                {agent.waiting ? "○" : "●"}
              </text>
              <text fg={theme().text.base} wrapMode="none" truncate flexShrink={1} minWidth={0}>
                {agent.title}
              </text>
            </box>
            <text fg={theme().text.muted} paddingLeft={2} wrapMode="none" truncate>
              {[agent.waiting ? "Waiting" : "Running", agent.agent, agent.model].filter(Boolean).join(" · ")}
            </text>
          </box>
        )}
      </For>
    </box>
  )
}

export default Plugin.define({
  id: "agents-sidebar",
  setup(context) {
    return context.ui.slot({
      append: "sidebar.content",
      render: (props) => <AgentsSidebar sessionID={props.sessionID} />,
    })
  },
})
