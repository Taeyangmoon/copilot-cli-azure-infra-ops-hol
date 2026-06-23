# Hands-on Lab — Operating Azure Infrastructure with GitHub Copilot CLI (5 hours)

> **In one line:** Run `copilot` (GitHub Copilot CLI) in your terminal and use **plain language** to query,
> deploy, automate, govern and cost-optimize Azure — and feel for yourself that *"this is genuinely useful for infra ops."*
>
> 🌐 한국어: [`lab-guide.md`](./lab-guide.md) · 🧾 Copy-paste prompts: [`prompts-cheatsheet.md`](./prompts-cheatsheet.md)

---

## Lab facts

- **Objectives:** by the end you can ① drive **Azure Resource Graph, `az`, Bicep, KQL, Policy, cost** from natural
  language via Copilot CLI; ② keep **safe habits** (isolated RG, `what-if` preview, per-command approval, plan mode);
  ③ hand your own recurring ops tasks to Copilot to cut repetitive work.
- **Level:** intermediate (basic Azure portal / `az` experience)
- **Duration:** **5 hours** (incl. 2 breaks) · **one person per station**
- **Azure services:** Resource Graph · Bicep/ARM · Virtual Network/NSG · Storage · small VM (B1s) · Log Analytics (KQL) · Azure Policy · Cost Management
- **Cost:** **about $0–3** (mostly free reads; compute is a B1s for a few hours). **Delete the resource group at the end → $0.**

> 🔐 **Designed to be safe even in a customer's production tenant.** Participant access is limited to
> **subscription Reader (read-only) + Contributor on your own lab RG (writes only in your RG)** — pre-configured by an admin.
> You can **see** production but you **cannot change or delete** it.

---

## 🧭 Big picture

```
  [ your terminal ]                     [ Azure subscription (prod tenant) ]
   $ copilot  ──language──▶  GitHub Copilot CLI
        │                       │  (runs `az` as a tool using YOUR az login)
        │                       ├─▶ READS  : Resource Graph · cost · logs     ← whole subscription OK
        │                       └─▶ WRITES : Bicep deploy · tags · policy      ← only your lab RG
        ▼
   before any change:  ① plan mode   ② what-if / dry-run preview   ③ approve each command
```

---

## 🚦 Safe-driving rules (keep these all day)

1. **Create/change only in your lab RG (`rg-copilotlab-<your-id>`).** Everything else is **read-only**.
2. **Preview with `what-if` / dry-run before changing** (deploys, deletes, policies — all of them).
3. When Copilot asks to run a command, **read it and approve per command**. **Never use `/allow-all`.**
4. For big tasks, **use plan mode (Shift+Tab)** first.
5. **Never print/store secrets** (keys, subscription IDs, connection strings). Use sample, not real, data.

> 💡 **Why so strict?** Copilot CLI is smart, but in production the key safeguard is *"a human reviews before it runs."*
> By default Copilot **asks for approval before any modifying/executing command** — that approval is your control point.

---

## Prerequisites (verify before you start)

- [ ] **GitHub Copilot subscription** + signed in to GitHub; `copilot` installed
- [ ] **Azure CLI (`az`)** installed + `az login` done (correct subscription)
- [ ] **Node.js LTS**, `git`, `ssh-keygen` available
- [ ] Your **lab RG `rg-copilotlab-<id>`** is visible (admin pre-created it)
- [ ] Pre-check passes:
  ```bash
  ./setup/precheck.sh --rg rg-copilotlab-<id>
  ```
  All items `[ OK ]`/`[WARN]` → good to go. `[FAIL]` → see the instructor.

---

# Modules (300 minutes total)

| Module | Time | Topic |
|---|---|---|
| **M0** | 0:00–0:30 | Setup & safe-driving |
| **M1** | 0:30–1:20 | Estate visibility — Resource Graph (read) |
| **M2** | 1:20–2:05 | IaC generation + `what-if` + deploy |
| ☕ | 2:05–2:15 | Break |
| **M3** | 2:15–3:05 | Operational automation — tag/clean/auto-shutdown |
| **M4** | 3:05–3:50 | Observability & troubleshooting — KQL |
| ☕ | 3:50–4:00 | Break |
| **M5** | 4:00–4:35 | Governance (audit) + cost |
| **M6** | 4:35–5:00 | BYOC + cleanup + retro |

> Each module flows **🎯Goal → ⌨️Try (prompt) → 💡Why → ✅Check → 🔒Safety**.
> Type the ⌨️ prompts straight into `copilot` (output may differ slightly — that's normal for AI).

---

## Module 0 — Setup & safe-driving (30 min)

**🎯 Goal:** start Copilot CLI, confirm your access scope, and learn approval / plan mode / what-if habits.

1. **Create an SSH key** (used in M2):
   ```bash
   ssh-keygen -t rsa -b 4096 -f ~/.ssh/copilotlab -N ''
   cat ~/.ssh/copilotlab.pub
   ```
2. **Start Copilot in a working folder:**
   ```bash
   mkdir -p ~/copilotlab && cd ~/copilotlab
   copilot
   ```
   - When asked to trust the folder, pick **`1. Yes, proceed`**.
   - If not logged in, run `/login`.
3. **First prompt — confirm your scope** (read-only, safe):
   > `Check my az login subscription and my permissions on the resource group rg-copilotlab-<my-id>. In plan mode, outline what we'll do today.`
   - When Copilot wants to run `az account show` / `az group show`, **review and approve (Yes)**.
4. **Try plan mode:** press `Shift+Tab` to toggle plan mode — Copilot will **plan before acting**.

> 💡 **Three approval options:** `1. Yes` (once — safest, default), `2. Yes, …for the session` (harmless repeats like reads only), `3. No, …` (reject and give feedback, e.g. "list only, don't delete").

> 💡 Also useful: `@file` to add a file to a prompt (e.g. `@~/.ssh/copilotlab.pub`), and `/diff` to review changes Copilot made.

✅ **Check:** Copilot shows your **subscription name** and **lab RG** correctly and proposes a plan.

🔒 **Safety:** everything run here was **read-only** — nothing changed.

---

## Module 1 — Estate visibility: Resource Graph (50 min)

**🎯 Goal:** use plain language to run **Azure Resource Graph (ARG)** and see scattered assets at a glance (read-only, free, instant).

⌨️ **Try, one at a time:**
> - `Show resources that have a public IP, as a table.`
> - `Find resources with no tags — include type and resource group.`
> - `Aggregate counts by region and by resource type.`
> - `Check whether any storage account has public network access enabled.`

- Copilot builds and runs `az graph query -q "..."`. It may ask to install the `resource-graph` extension — **approve**.

> 💡 **Why ARG?** It queries **every resource across the subscription, very fast**, read-only and **free** — perfect for
> spotting security exposure, missing tags, and asset distribution.

✅ **Check:** you got **table results** for at least 3 different questions.

🔒 **Safety:** all reads. You **looked** across the subscription but **changed nothing**.

---

## Module 2 — IaC generation + `what-if` + deploy (45 min)

**🎯 Goal:** have Copilot write **Bicep** (VNet + secure storage + small VM), **preview with `what-if`**, then deploy **only to your lab RG**.

⌨️ **Try:**
> `Create secure-by-default infrastructure as Bicep:
> ① a small VNet and NSG (no inbound from the internet),
> ② a storage account (public network disabled, no public blobs, TLS1.2),
> ③ a Standard_B1s Linux VM (no public IP, SSH-key auth).
> Use my SSH public key at @~/.ssh/copilotlab.pub. Save it as main.bicep.`

1. Copilot generates `main.bicep`. Review with `/diff`.
2. **Preview before deploy:**
   > `Before deploying, run what-if against rg-copilotlab-<my-id> and show what will be created.`
3. **Deploy** (if the preview looks right):
   > `Good. Now deploy to my lab RG only.`
4. **Incremental change:**
   > `Add an environment=lab tag to the storage account, show the what-if diff, then apply.`

> 💡 **`what-if` is the point** — it shows exactly what will be created/modified/deleted before you commit. Always preview, then apply.

> 💡 **Why Bicep?** Declarative → repeatable, reviewable, version-controlled. Copilot writes the draft so you don't memorize syntax.

✅ **Check:** `az resource list -g rg-copilotlab-<id> -o table` shows **VNet, storage, VM**.
Reference solution: [`assets/bicep/main.bicep`](./assets/bicep/main.bicep).

🔒 **Safety:** confirm every deploy includes **`-g rg-copilotlab-<id>`**. Storage is **public-disabled**; the VM has **no public IP**.

---

## ☕ Break (10 min)

---

## Module 3 — Operational automation: tag / clean / auto-shutdown (50 min)

**🎯 Goal:** let Copilot script recurring ops. Anything risky → **dry-run first**.

⌨️ **Try:**
> - `Write a script that finds untagged resources in my lab RG and adds owner=<my-id>. First do a DRY RUN showing the targets only; apply after I confirm.`
> - `Make this VM auto-shutdown every day at 19:00 KST (to save cost).`
> - `Find public IPs that aren't attached to anything and unattached disks in this subscription. List only, don't delete.`

> 💡 **Why dry-run?** Bulk tag/clean ops should be **verified first**. Train Copilot into "list → confirm → apply".

> 💡 **The ops aha:** tag cleanup / nightly shutdown / waste hunting — done with a sentence.

✅ **Check:** tags were applied (`az resource list ... --query "[].tags"`) and the VM auto-shutdown schedule is set.

🔒 **Safety:** writes (tagging, auto-shutdown) only on **your lab RG / your VM**. The waste hunt is subscription-wide but **read-only**.

---

## Module 4 — Observability & troubleshooting: KQL (45 min)

**🎯 Goal:** create a small **Log Analytics** workspace and turn natural language into **KQL** to diagnose.

⌨️ **Try:**
> - `Create a small Log Analytics workspace in my lab RG (30-day retention, low cost). what-if first.`
> - `Show the last hour of CPU for the VM I just created (as a metric).`
> - `Assume "the VM is unresponsive" — walk me through what to check, with KQL and az commands, and run them.`
> - `Write KQL that lists recent deployments / resource changes in this subscription, in time order.`

> 💡 **Why hand KQL to Copilot?** KQL is powerful but takes time to learn. Natural language gives you a **draft query + explanation**
> instantly, so you can narrow root-cause faster (lower MTTR).

✅ **Check:** the workspace exists, and you got VM metric values plus at least one **working KQL result**.

🔒 **Safety:** workspace lives in **your lab RG**. Metric/activity reads are **read-only**.

---

## ☕ Break (10 min)

---

## Module 5 — Governance (audit) + cost (35 min)

**🎯 Goal:** practice **non-destructive** governance (Policy `audit`) and **cost visibility**.

⌨️ **Governance (assign a BUILT-IN audit policy to your RG):**
> `Scoped to my lab RG only, assign a built-in audit-effect policy — e.g. "Audit resource location matches resource group location". Then show the compliance state of that RG.`

- Copilot runs `az policy assignment create --scope <lab RG> --policy <built-in audit policy>` → it **flags** violations, never blocks.
- Compliance evaluation is **asynchronous** — results may lag (`az policy state list -g <lab RG>`).

> 💡 **Why assign a built-in?** Creating a custom policy **definition** needs subscription-scope rights, which participants
> don't have in a production tenant (`Contributor` excludes `Microsoft.Authorization/*/Write`). So the admin pre-grants only
> **`Resource Policy Contributor` at the lab RG**, and the lab **assigns built-in policies to the RG** safely.
> Ask Copilot to *"draft the JSON for an audit policy requiring an owner tag"* to **author** one (without applying it).

⌨️ **Cost:**
> - `Find cost-waste candidates in this subscription (unused disks, unattached public IPs, etc.).`
> - `Summarize Azure Advisor cost recommendations.`
> - `Summarize the last 30 days of cost trend.`

> 💡 **Why `audit`?** In a production tenant, `deny` policies actually block creation. `audit` blocks nothing and just reports
> non-compliance — so you can check compliance safely. This lab always uses **`audit` + lab-RG scope** (never subscription/MG).

✅ **Check:** a policy **assignment** was created (`az policy assignment list -g rg-copilotlab-<id>`), compliance query works (results are async), and you have a **cost-waste candidate list**.

🔒 **Safety:** policy is **`audit` (non-blocking) + lab-RG scope** only. Policy rights are limited to **`Resource Policy Contributor` at the lab RG** — no impact on the subscription/MG.

---

## Module 6 — BYOC + cleanup + retro (25 min)

**🎯 Goal:** put your own ops problem to Copilot, clean up, and share takeaways.

1. **BYOC (Bring Your Own Challenge)** — pick one recurring ops task and try it. Examples:
   > - `Estimate resources that look unused for 30+ days and make a report.`
   > - `Build a table auditing the security settings (public access, TLS) of all storage accounts.`
   > - `Collect my common checks into a reusable shell script.`
   - Reads / script generation work subscription-wide; **writes only land in your lab RG** (so it's safe).
2. **Teardown** — cost to zero:
   ```bash
   ./cleanup.sh --rg rg-copilotlab-<my-id>
   ```
   or ask Copilot: `Safely delete my lab RG and confirm nothing is left.`
3. **Retro** — share the one thing that impressed you most and the one thing you'll use next week. Grab the cheat sheet.

✅ **Check:** `az group show -n rg-copilotlab-<my-id>` returns a **not-found error** (deleted) → **cost is $0**.

🔒 **Safety:** `cleanup.sh` refuses to delete anything not starting with `rg-copilotlab-` (protects production).

---

## 🧩 Optional appendices (fast teams)

- **Appendix A — Keyless CI/CD (GitHub Actions + OIDC):** [`appendix-a-cicd-oidc.md`](./appendix-a-cicd-oidc.md)
- **Appendix B — Connect Azure MCP:** [`appendix-b-azure-mcp.md`](./appendix-b-azure-mcp.md)

---

## 🆘 Common blockers

| Symptom | Fix |
|---|---|
| `copilot` not found | install GitHub Copilot CLI + `/login` |
| `az` permission error | `az login` / `az account set --subscription <id>` |
| Lab RG not visible | ask the instructor to bootstrap (role propagation can take a few minutes) |
| Deploy blocked by policy (`deny`) | likely a prod-tenant policy — see instructor; never change outside the lab RG |
| Copilot suggests a wrong command | **reject (No)** and give feedback "differently: …"; retry in plan mode |
| VM deploy fails (SSH key) | check `~/.ssh/copilotlab.pub` path/contents (M0 step 1) |

---

## 📚 References

- GitHub Copilot CLI — <https://docs.github.com/en/copilot/how-tos/use-copilot-agents/use-copilot-cli>
- Azure Resource Graph — <https://learn.microsoft.com/azure/governance/resource-graph/overview>
- Bicep `what-if` — <https://learn.microsoft.com/azure/azure-resource-manager/bicep/deploy-what-if>
- Azure Policy — <https://learn.microsoft.com/azure/governance/policy/overview>
- Cost Management — <https://learn.microsoft.com/azure/cost-management-billing/costs/overview-cost-management>
- Log Analytics (KQL) — <https://learn.microsoft.com/azure/azure-monitor/logs/log-analytics-overview>

> ⚠️ Pricing/features/screens are **current as of writing** and may change. Re-confirm limits/pricing on official pages.

---

## 🧹 Cleanup checklist (required before you leave)

- [ ] Run `./cleanup.sh --rg rg-copilotlab-<my-id>`
- [ ] `az group show -n rg-copilotlab-<my-id>` errors (= deleted)
- [ ] (Instructor) confirm all RGs gone: `az group list --query "[?tags.lab=='copilot-cli-infra-ops'].name" -o tsv`
