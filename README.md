# Kelvin support inbox review queue

Ruby on Rails prototype for the invented ID8NXT client data.

With Ruby 4.0.10 available, run one command:

```sh
bin/demo
```

Open http://localhost:3000. The page reads the committed `output.json` and shows all 24 messages in a priority-sorted review queue. Filter urgent work, human review cases, or drafts, then select a message to see its route, reason, ticket, and draft source. It does not send email or make API calls when you refresh it. The committed run has seven GPT drafts, two source-backed fallback drafts, and 15 human review cases.

To regenerate the queue with GPT, set `OPENAI_API_KEY` in your environment or put `OPENAI_API_KEY=your_key` in a local `.env.local` file, then run `bin/analyze`. It calls `gpt-6-luna` for the nine eligible status requests and atomically replaces `output.json`. A draft that omits ticket facts or exposes internal field names falls back to a rule template; an API error stops the run without replacing the previous output. The client note is in `CLIENT_NOTE.md`.

The ticket export was taken at 07:00, before all 24 emails. Agents must check the live ticket system and edit each draft before sending. Ruby rules prevent sensitive, safety, complaint, refund, cancellation, and repeat messages from reaching the model. Each model request contains one eligible email and its matched ticket facts, not the full inbox. The request sets `store: false` and uses a JSON schema. No attachment is read, and no order, refund, or ticket is changed.

## How I checked it

```sh
ruby test/inbox_triage_test.rb && ruby test/open_ai_draft_test.rb
```

The six tests check that all 24 messages get a result, including nine drafts; that sensitive or unclear messages m03, m08, m11, m14, m15, m20, and m22 get no draft; and that only nine safe status requests reach the model, never m08. They also check that a draft failing the fact check falls back to the ticket template, that an API request includes one ticket with `store: false`, and that a GPT draft mentioning an agent check is rejected.

The committed `output.json` came from a live `bin/analyze` run: nine GPT calls produced seven drafts that passed the fact check, while two fell back to templates. The customer-facing wording was then edited to remove internal agent instructions. I also ran `bin/demo` from a fresh clone and checked that the queue and filters loaded.

## 1,800 emails a week: pilot estimate

The sample has 9 of 24 messages eligible for GPT drafts (37.5%). At that same rate, 1,800 emails would mean about 675 GPT calls per week; the other 1,125 would use deterministic routing to agents. This is a planning estimate from one invented day, not a measured production mix.

At the current GPT-6 Luna standard rates of $0.10 per million input tokens and $0.50 per million output tokens, an assumed 1,000 input tokens and 200 output tokens per eligible email costs about **$0.14 per week** (675 × $0.0002), or about **$0.58 per month** using 4.33 weeks. At a conservative 5,000 input and 500 output tokens per call, it is about **$0.51 per week**. These figures cover model tokens only; hosting, monitoring, retries, taxes, and staff review are separate. Measure real token usage and eligibility during a pilot before budgeting production. [Current GPT-6 Luna pricing](https://developers.openai.com/api/docs/models/gpt-6-luna)

## How agents review and improve it

1. Start with the **Urgent** and **Human review** filters. Agents handle safety, identity documents, complaints, refunds, cancellations, and repeated contacts themselves.
2. For a draft, compare the ticket ID, date, time slot, and status against the live service system. Edit or discard the draft, then send it through the existing support inbox.
3. Record the final route, edited reply, reason for the change, and agent decision in the support system. A weekly sample of sent and escalated cases should be checked for wrong routing, unsupported claims, and repeat-contact handling.
4. Change routing rules or prompts only against reviewed examples, then rerun a fixed test set before release. Keep agent approval on every reply until the team has measured reliable results for a narrow request type.

**One thing I would change next:** connect the queue to live ticket data and let the team record corrections during a limited pilot.

## Screen recording

Not included. The current preview is local and I did not create a shareable recording.
