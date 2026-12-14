// admin.js — the internal operations tool: moderation (M10-B), analytics and flags (M10-C).
// DEV ONLY (see index.html).
//
// THREE RULES THIS FILE KEEPS:
//   1. THE SERVER DECIDES. Role, permissions, what may be read and what may be decided all come
//      from `admin-moderation` / `admin-analytics`; the page only hides controls the server
//      would refuse anyway. A SUPPRESSED analytics cell arrives with no value and is never
//      estimated here.
//   2. USER TEXT IS TEXT. A report narrative is written by a member of the public; it is only
//      ever placed with `textContent`, never `innerHTML` — a narrative containing markup must
//      render as characters (tested by the hosted suite with a `<script>` narrative).
//   3. NOTHING PERSISTS IN THE BROWSER. The session lives in memory; reloading signs out. No
//      localStorage, no cookies of our own, nothing for another user of the machine to find.
"use strict";

(() => {
  const CFG = window.TWINNIN_ADMIN_CONFIG || {};
  const STR = window.TWINNIN_ADMIN_STRINGS;
  let lang = (navigator.language || "en").toLowerCase().startsWith("fr") ? "fr" : "en";
  let token = null;      // in memory only
  let me = null;         // { display_name, role, permissions } — from the server
  let current = null;    // the report open in the detail view
  let currentUser = null; // CR-062: the account open in the user view (in memory only)
  let currentCase = null; // the support case open in the case view (M10-D)

  const $ = (id) => document.getElementById(id);
  // English is the fallback for a string with no French: the CR-062 Users tab is English-only by decision.
  const t = (k) => STR[lang][k] ?? STR.en[k] ?? k;
  const map = (name) => STR[lang][name] || STR.en[name] || {};
  const can = (p) => !!me && me.permissions.includes(p);

  function el(tag, text, cls) {
    const e = document.createElement(tag);
    if (text !== undefined && text !== null) e.textContent = String(text);
    if (cls) e.className = cls;
    return e;
  }

  function applyStrings() {
    document.documentElement.lang = lang === "fr" ? "fr-CA" : "en-CA";
    document.querySelectorAll("[data-t]").forEach((n) => { n.textContent = t(n.dataset.t); });
    $("lang").textContent = lang === "fr" ? "English" : "Français";
    $("lang").setAttribute("lang", lang === "fr" ? "en" : "fr");
    if (me) $("who").textContent = `${me.display_name} · ${me.role}`;
    if (!$("queue").hidden) loadQueue();
    if (!$("detail").hidden && current) renderDetail(current);
    if (!$("analytics").hidden) loadAnalytics();
    if (!$("flags").hidden) loadFlags();
    if (!$("support").hidden) loadSupport();
    if (!$("case").hidden && currentCase) renderCase(currentCase);
    if (!$("user").hidden && currentUser) renderUser(currentUser);
    if ($("sort-login")) renderSortHeaders();
    if (!$("photos").hidden) loadPhotos();
    if (!$("verify").hidden) loadVerify();
  }

  const SECTIONS = ["signin", "queue", "detail", "analytics", "flags", "support", "case", "users", "user", "photos",
                    "verify"];
  function show(id) {
    for (const s of SECTIONS) $(s).hidden = s !== id;
    $("signout").hidden = id === "signin";
    $("nav").hidden = id === "signin";
    const navOf = { queue: "nav-reports", detail: "nav-reports", analytics: "nav-analytics", flags: "nav-flags",
                    support: "nav-support", "case": "nav-support",
                    users: "nav-users", user: "nav-users", photos: "nav-photos", verify: "nav-verify" };
    for (const b of ["nav-reports", "nav-analytics", "nav-flags", "nav-support", "nav-users", "nav-photos",
                     "nav-verify"]) {
      if (navOf[id] === b) $(b).setAttribute("aria-current", "page");
      else $(b).removeAttribute("aria-current");
    }
  }

  // Sections the SERVER says this operator may use; the first one is the landing view.
  async function landing() {
    $("nav-reports").hidden = !can("reports.read");
    $("nav-analytics").hidden = !can("analytics.read");
    $("nav-flags").hidden = !can("flags.read");
    $("nav-support").hidden = !can("support.read");
    $("nav-users").hidden = !can("users.read");
    $("nav-photos").hidden = !can("media.review");
    $("nav-verify").hidden = !can("verification.review");
    if (can("reports.read")) { show("queue"); await loadQueue(); }
    else if (can("support.read")) { show("support"); await loadSupport(); }
    else if (can("analytics.read")) { show("analytics"); await loadAnalytics(); }
    else if (can("flags.read")) { show("flags"); await loadFlags(); }
  }

  async function call(body, fn = "admin-moderation") {
    const r = await fetch(`${CFG.url}/functions/v1/${fn}`, {
      method: "POST",
      headers: {
        "content-type": "application/json",
        apikey: CFG.publishableKey,
        authorization: `Bearer ${token}`,
        "x-region": "ca-central-1",
      },
      body: JSON.stringify(body),
    });
    const json = await r.json().catch(() => ({}));
    if (!r.ok) throw Object.assign(new Error(json.error || "error"), { code: json.error, status: r.status });
    return json;
  }

  function errorCopy(e) {
    return ({
      already_reviewed: t("errAlreadyReviewed"),
      not_reviewable: t("errNotReviewable"),
      operator_forbidden: t("errForbidden"),
      not_an_operator: t("notOperator"),
      outcome_required: t("errOutcome"),
      reason_required: t("errReason"),
      range_invalid: t("errRange"),
      flag_protected: t("errFlagProtected"),
      flag_shape_invalid: t("errFlagShape"),
      invalid_flag_key: t("errFlagKey"),
      flag_live_version_exists: t("errFlagLive"),
      flag_transition: t("errFlagTransition"),
      flag_jurisdiction_unknown: t("errFlagScope"),
      description_required: t("errFlagDesc"),
      support_transition: t("errSupportTransition"),
      case_resolved: t("errCaseResolved"),
      resolution_required: t("errResolution"),
      body_invalid: t("errBody"),
      review_required: t("errReviewRequired"),
      duration_invalid: t("errDuration"),
      already_restricted: t("errAlreadyRestricted"),
      already_lifted: t("errAlreadyLifted"),
      rationale_required: t("errRationale"),
      appeal_not_independent: t("errNotIndependent"),
      use_appeal_decision: t("errUseAppeal"),
      operator_entry_disabled: t("errSwitchedOff"),
      verification_required: t("errVerificationRequired"),
      verification_incomplete: t("errVerificationRequired"),
      export_link_unavailable: t("errLinkUnavailable"),
      query_invalid: t("errQuery"),
      bio_may_only_be_cleared_or_trimmed: t("errBioRewrite"),
      value_invalid: t("errValue"),
      field_not_correctable: t("errValue"),
      not_a_test_account: t("errNotTestAccount"),
      dev_only: t("errDevOnly"),
      transition_not_permitted: t("errTransition"),
    })[e.code] || t("errGeneric");
  }

  // ------------------------------------------------------------- sign in
  $("signin-form").addEventListener("submit", async (ev) => {
    ev.preventDefault();
    $("signin-error").textContent = "";
    try {
      const r = await fetch(`${CFG.url}/auth/v1/token?grant_type=password`, {
        method: "POST",
        headers: { "content-type": "application/json", apikey: CFG.publishableKey },
        body: JSON.stringify({ email: $("email").value.trim(), password: $("password").value }),
      });
      const j = await r.json().catch(() => ({}));
      $("password").value = "";
      if (!r.ok || !j.access_token) throw new Error("auth");
      token = j.access_token;
      me = await call({ action: "whoami" });
      $("who").textContent = `${me.display_name} · ${me.role}`;
      await landing();
    } catch (e) {
      token = null; me = null;
      $("signin-error").textContent = e.code === "not_an_operator" ? t("notOperator") : t("signInFailed");
    }
  });

  $("signout").addEventListener("click", () => {
    token = null; me = null; current = null;
    $("who").textContent = "";
    show("signin");
  });

  $("lang").addEventListener("click", () => { lang = lang === "fr" ? "en" : "fr"; applyStrings(); });
  $("nav-reports").addEventListener("click", async () => { current = null; show("queue"); await loadQueue(); });
  $("nav-analytics").addEventListener("click", async () => { show("analytics"); await loadAnalytics(); });
  $("nav-flags").addEventListener("click", async () => { show("flags"); await loadFlags(); });
  $("nav-support").addEventListener("click", async () => { currentCase = null; show("support"); await loadSupport(); });

  // ------------------------------------------------------------- queue
  async function loadQueue() {
    const tbody = $("queue-table").querySelector("tbody");
    const { reports } = await call({ action: "queue", include_reviewed: $("show-reviewed").checked });
    tbody.replaceChildren();
    $("queue-empty").hidden = reports.length > 0;
    $("queue-table").hidden = reports.length === 0;
    for (const r of reports) {
      const tr = el("tr");
      const reason = el("td");
      if (r.priority) reason.append(el("span", t("priority"), "tag priority"), " ");
      reason.append(el("span", STR[lang].reasons[r.reason] || r.reason));
      tr.append(reason);
      tr.append(el("td", new Date(r.created_at).toLocaleString(lang === "fr" ? "fr-CA" : "en-CA")));
      const j = el("td", `${r.reporter_jurisdiction} → ${r.subject_jurisdiction}`);
      if (r.cross_border) j.append(" ", el("span", t("crossBorderShort"), "tag"));
      tr.append(j);
      tr.append(el("td", `${r.subject_open_reports} / ${r.subject_total_reports}`));
      const st = el("td", r.reviewed_at ? t("reviewed") : t("waiting"));
      if (r.also_blocked) st.append(el("div", t("alsoBlocked"), "hint"));
      tr.append(st);
      const btn = el("button", t("open"));
      btn.type = "button";
      btn.setAttribute("aria-label", `${t("open")}: ${STR[lang].reasons[r.reason] || r.reason}`);
      btn.addEventListener("click", () => openReport(r.report_id));
      const cell = el("td");
      cell.append(btn);
      tr.append(cell);
      tbody.append(tr);
    }
  }
  $("show-reviewed").addEventListener("change", loadQueue);

  // ------------------------------------------------------------- detail
  async function openReport(id) {
    $("detail-error").textContent = "";
    const { report } = await call({ action: "report", report_id: id });
    current = report;
    renderDetail(report);
    show("detail");
    $("detail-h").focus?.();
  }

  function renderDetail(r) {
    $("detail-h").textContent = STR[lang].reasons[r.reason] || r.reason;
    const facts = $("facts");
    facts.replaceChildren();
    const fact = (k, v) => { facts.append(el("dt", t(k)), el("dd", v)); };
    fact("factReceived", new Date(r.created_at).toLocaleString(lang === "fr" ? "fr-CA" : "en-CA"));
    fact("factReporter", `${r.reporter_id} (${r.reporter_jurisdiction})`);
    fact("factSubject", `${r.subject_id} (${r.subject_jurisdiction})`);
    fact("factContext", [r.conversation_id, r.session_id].filter(Boolean).join(" · ") || "—");
    fact("factStatus", r.reviewed_at ? t("reviewed") : t("waiting"));
    // CR-051 (F2): repeats while open are merged into this report, never discarded.
    fact("factSubmissions", String(r.repeat_count ?? 1));
    $("crossborder").hidden = !r.cross_border;

    // USER TEXT IS TEXT.
    $("narrative").textContent = r.narrative ?? t("noNarrative");

    // Additional statements given while the report was open. USER TEXT IS TEXT here too.
    const adds = $("additions");
    adds.replaceChildren();
    const extra = r.additional_statements || [];
    if (!extra.length) adds.append(el("li", t("noAdditions")));
    for (const a of extra) {
      const li = el("li", new Date(a.at).toLocaleString(lang === "fr" ? "fr-CA" : "en-CA"));
      const body = el("pre", "", "narrative");
      body.textContent = a.narrative;
      li.append(body);
      adds.append(li);
    }

    const hist = $("history");
    hist.replaceChildren();
    if (!r.reviews.length) hist.append(el("li", t("noHistory")));
    for (const v of r.reviews) {
      const li = el("li", `${new Date(v.at).toLocaleString(lang === "fr" ? "fr-CA" : "en-CA")} — ${v.operator}: ${STR[lang].outcomes[v.outcome] || v.outcome}`);
      if (v.note) li.append(el("div", v.note, "hint"));
      hist.append(li);
    }

    const outcomes = $("outcomes");
    outcomes.replaceChildren();
    for (const [key, label] of Object.entries(STR[lang].outcomes)) {
      const id = `o-${key}`;
      const input = Object.assign(el("input"), { type: "radio", name: "outcome", value: key, id });
      const lab = el("label", label);
      lab.htmlFor = id;
      const row = el("div", null, "radio");
      row.append(input, lab);
      outcomes.append(row);
    }
    $("review-form").hidden = !!r.reviewed_at || !can("reports.review");
    $("reopen-form").hidden = !r.reviewed_at || !can("reports.reopen");
    loadEnforcement(r);
  }

  // ------------------------------------------------------------- enforcement (M11-A, CR-047)
  // The SERVER decides who may apply which kind (moderator: temporary only) and refuses before
  // a violation review; this only hides what it would refuse. The rationale is operator-only.
  async function loadEnforcement(r) {
    const box = $("enforcement");
    box.hidden = !can("enforcement.read");
    if (box.hidden) return;
    const kinds = ["temporary_restriction", "suspension", "permanent"].filter((k) =>
      can({ temporary_restriction: "enforcement.apply_temporary", suspension: "enforcement.apply_suspension",
            permanent: "enforcement.apply_permanent" }[k]));
    const kindSel = $("enf-kind");
    kindSel.replaceChildren(...kinds.map((k) => Object.assign(el("option", STR[lang].enfKinds[k]), { value: k })));
    $("enf-category").replaceChildren(...Object.entries(STR[lang].enfCategories)
      .map(([k, v]) => Object.assign(el("option", v), { value: k })));
    $("enf-form").hidden = kinds.length === 0 || !r.reviewed_at;
    const list = $("enf-list");
    list.replaceChildren();
    try {
      const { restrictions } = await call({ action: "restrictions", report_id: r.report_id });
      if (!restrictions.length) list.append(el("li", t("enfNone")));
      for (const x of restrictions) {
        const until = x.expires_at ? new Date(x.expires_at).toLocaleDateString(lang === "fr" ? "fr-CA" : "en-CA") : t("enfNoEnd");
        const li = el("li", `${STR[lang].enfKinds[x.kind]} · ${STR[lang].enfCategories[x.category]} · ${until}`
          + (x.lifted_at ? ` · ${t("enfLifted")}` : x.active ? ` · ${t("enfActive")}` : ""));
        li.append(el("div", `${x.applied_by}: ${x.rationale}`, "hint"));
        if (x.active && can("enforcement.lift")) {
          const b = el("button", t("enfLift"));
          b.type = "button";
          b.addEventListener("click", async () => {
            $("detail-error").textContent = "";
            try {
              await call({ action: "lift", restriction_id: x.restriction_id, reason: $("enf-lift-reason").value });
              $("enf-lift-reason").value = "";
              await loadEnforcement(r);
            } catch (e) { $("detail-error").textContent = errorCopy(e); }
          });
          li.append(b);
        }
        list.append(li);
      }
    } catch (e) {
      $("detail-error").textContent = errorCopy(e);
    }
  }

  $("enf-form").addEventListener("submit", async (ev) => {
    ev.preventDefault();
    $("detail-error").textContent = "";
    const kind = $("enf-kind").value;
    try {
      await call({
        action: "restrict", report_id: current.report_id, kind, category: $("enf-category").value,
        days: kind === "permanent" ? null : Number($("enf-days").value), rationale: $("enf-rationale").value,
      });
      $("enf-days").value = ""; $("enf-rationale").value = "";
      await loadEnforcement(current);
    } catch (e) {
      $("detail-error").textContent = errorCopy(e);
    }
  });

  $("back").addEventListener("click", async () => { current = null; show("queue"); await loadQueue(); });

  $("review-form").addEventListener("submit", async (ev) => {
    ev.preventDefault();
    const chosen = document.querySelector('input[name="outcome"]:checked');
    $("detail-error").textContent = "";
    try {
      await call({ action: "review", report_id: current.report_id, outcome: chosen?.value, note: $("note").value || undefined });
      $("note").value = "";
      await openReport(current.report_id);
    } catch (e) {
      $("detail-error").textContent = errorCopy(e);
    }
  });

  $("reopen-form").addEventListener("submit", async (ev) => {
    ev.preventDefault();
    $("detail-error").textContent = "";
    try {
      await call({ action: "reopen", report_id: current.report_id, reason: $("reopen-reason").value });
      $("reopen-reason").value = "";
      await openReport(current.report_id);
    } catch (e) {
      $("detail-error").textContent = errorCopy(e);
    }
  });

  // ------------------------------------------------------------- analytics (M10-C)
  const locale = () => (lang === "fr" ? "fr-CA" : "en-CA");
  const isoDay = (d) => d.toISOString().slice(0, 10);

  async function loadAnalytics() {
    $("analytics-error").textContent = "";
    // Closed ISO WEEKS only (0079): the range ends on the last Sunday before today (UTC) and
    // starts on a Monday. Each cell is one week — the server serves no totals, and the page
    // computes none (a total minus the visible cells would be the hidden one).
    const to = new Date(); to.setUTCDate(to.getUTCDate() - (to.getUTCDay() || 7));
    const from = new Date(to); from.setUTCDate(from.getUTCDate() - (7 * Number($("range").value) - 1));
    $("analytics-range").textContent = `${isoDay(from)} → ${isoDay(to)} (UTC)`;
    const tbody = $("analytics-table").querySelector("tbody");
    try {
      const { rows } = await call({ action: "dashboard", from: isoDay(from), to: isoDay(to) }, "admin-analytics");
      tbody.replaceChildren();
      $("analytics-empty").hidden = rows.length > 0;
      $("analytics-table").hidden = rows.length === 0;
      let last = null;
      for (const r of rows) {
        const tr = el("tr");
        tr.append(el("td", r.metric === last ? "" : (STR[lang].metrics[r.metric] || r.metric), "metric"));
        last = r.metric;
        tr.append(el("td", r.week_start));
        tr.append(el("td", `${r.jurisdiction_code} · ${r.locale}`));
        // SUPPRESSED: no number exists on this side to show, and none is guessed.
        tr.append(r.suppressed ? el("td", t("suppressed"), "hint")
                               : el("td", Number(r.value).toLocaleString(locale()), "num"));
        tbody.append(tr);
      }
    } catch (e) {
      $("analytics-error").textContent = errorCopy(e);
    }
  }
  $("range").addEventListener("change", loadAnalytics);

  // ------------------------------------------------------------- flags (M10-C)
  const list = (v) => v.split(",").map((x) => x.trim()).filter(Boolean);

  async function loadFlags() {
    $("flag-form").hidden = !can("flags.manage");
    const tbody = $("flags-table").querySelector("tbody");
    try {
      const { flags } = await call({ action: "flags" }, "admin-analytics");
      tbody.replaceChildren();
      $("flags-empty").hidden = flags.length > 0;
      $("flags-table").hidden = flags.length === 0;
      for (const f of flags) {
        const tr = el("tr");
        const name = el("td");
        name.append(el("div", `${f.flag_key} v${f.version}`, "metric"), el("div", f.description, "hint"));
        tr.append(name);
        tr.append(el("td", STR[lang].flagStates[f.state] || f.state));
        tr.append(el("td", f.variants.map((v, i) => `${v} ${f.weights[i]}%`).join(" · ")));
        tr.append(el("td", f.jurisdictions ? f.jurisdictions.join(", ") : t("allJurisdictions")));
        const act = el("td", null, "actions");
        const out = el("div", null, "hint");
        const button = (label, fn) => {
          const b = el("button", label);
          b.type = "button";
          b.setAttribute("aria-label", `${label}: ${f.flag_key} v${f.version}`);
          b.addEventListener("click", fn);
          act.append(b);
        };
        button(t("population"), async () => {
          try {
            const { population } = await call({ action: "flag_population", key: f.flag_key, version: f.version }, "admin-analytics");
            out.textContent = population.map((p) => `${p.variant}: ${p.suppressed ? t("suppressed") : p.people}`).join(" · ");
          } catch (e) { out.textContent = errorCopy(e); }
        });
        if (can("flags.manage") && f.state === "draft") button(t("start"), () => changeState(f, "flag_start"));
        if (can("flags.manage") && f.state !== "stopped") button(t("stop"), () => changeState(f, "flag_stop"));
        act.append(out);
        tr.append(act);
        tbody.append(tr);
      }
    } catch (e) {
      $("flags-error").textContent = errorCopy(e);
    }
  }

  async function changeState(f, action) {
    $("flags-error").textContent = "";
    try {
      await call({ action, key: f.flag_key, version: f.version, reason: $("flag-reason").value }, "admin-analytics");
      $("flag-reason").value = "";
      await loadFlags();
    } catch (e) {
      $("flags-error").textContent = errorCopy(e);
    }
  }

  $("flag-form").addEventListener("submit", async (ev) => {
    ev.preventDefault();
    $("flags-error").textContent = "";
    const scope = list($("f-scope").value);
    try {
      await call({
        action: "flag_create",
        key: $("f-key").value.trim(),
        description: $("f-desc").value,
        variants: list($("f-variants").value),
        weights: list($("f-weights").value).map(Number),
        jurisdictions: scope.length ? scope : null,
        reason: $("flag-reason").value,
      }, "admin-analytics");
      for (const id of ["f-key", "f-desc", "f-variants", "f-weights", "f-scope", "flag-reason"]) $(id).value = "";
      await loadFlags();
    } catch (e) {
      $("flags-error").textContent = errorCopy(e);
    }
  });

  // ------------------------------------------------------------- support (M10-D)
  // THERE IS NO SEARCH: an operator reaches a person only through a case that person opened.
  // The person's words are placed with textContent, exactly as written, never translated.
  const sup = (body) => call(body, "admin-support");
  const when = (v) => (v ? new Date(v).toLocaleString(locale()) : "—");

  async function loadSupport() {
    $("support-error").textContent = "";
    const tbody = $("support-table").querySelector("tbody");
    try {
      const { cases } = await sup({ action: "queue", include_resolved: $("show-resolved").checked });
      tbody.replaceChildren();
      $("support-empty").hidden = cases.length > 0;
      $("support-table").hidden = cases.length === 0;
      for (const c of cases) {
        const tr = el("tr");
        const cat = el("td");
        if (c.urgent) cat.append(el("span", t("urgent"), "tag urgent"), " ");
        cat.append(el("span", STR[lang].supportCategories[c.category] || c.category));
        tr.append(cat);
        tr.append(el("td", STR[lang].supportStatuses[c.status] || c.status));
        const due = el("td", when(c.first_response_due));
        if (c.overdue) due.append(" ", el("span", t("overdue"), "tag urgent"));
        tr.append(due);
        tr.append(el("td", `${c.jurisdiction_code} · ${c.locale}`));
        tr.append(el("td", c.assigned_to || "—"));
        const b = el("button", t("open"));
        b.type = "button";
        b.setAttribute("aria-label", `${t("open")}: ${STR[lang].supportCategories[c.category] || c.category}`);
        b.addEventListener("click", () => openCase(c.case_id));
        const cell = el("td"); cell.append(b); tr.append(cell);
        tbody.append(tr);
      }
    } catch (e) {
      $("support-error").textContent = errorCopy(e);
    }
  }
  $("show-resolved").addEventListener("change", loadSupport);

  async function openCase(id) {
    $("case-error").textContent = "";
    $("case-diagnostics").hidden = true;
    $("case-resource-list").hidden = true;
    try {
      const { case: c } = await sup({ action: "case", case_id: id });
      currentCase = c;
      renderCase(c);
      show("case");
    } catch (e) {
      $("support-error").textContent = errorCopy(e);
    }
  }

  function renderCase(c) {
    $("case-h").textContent = STR[lang].supportCategories[c.category] || c.category;
    $("case-escalated").hidden = c.status !== "escalated";
    const facts = $("case-facts");
    facts.replaceChildren();
    const fact = (k, v) => { facts.append(el("dt", t(k)), el("dd", v)); };
    fact("colStatus", STR[lang].supportStatuses[c.status] || c.status);
    fact("factReceived", when(c.created_at));
    fact("colSegment", `${c.jurisdiction_code} · ${c.locale}`);
    fact("colAssigned", c.assigned_to || "—");
    if (c.resolution) fact("resolutionLabel", STR[lang].resolutions[c.resolution] || c.resolution);
    const list = $("case-thread");
    list.replaceChildren();
    for (const m of c.messages) {
      const li = el("li", null, m.internal ? "internal" : "");
      const who = m.from === "user" ? t("fromPerson") : `${m.operator}${m.internal ? " · " + t("internalNote") : ""}`;
      li.append(el("div", `${who} — ${when(m.at)}`, "hint"), el("div", m.body, "body"));
      list.append(li);
    }
    const escalated = c.status === "escalated";
    const mayAct = can("support.handle") && (!escalated || can("support.escalations"));
    $("case-reply-form").hidden = !mayAct || c.status === "resolved";
    $("case-take").hidden = !mayAct || c.status === "resolved";
    $("case-diag").hidden = !can("support.diagnostics");
    $("case-escalate").hidden = !mayAct || escalated || c.status === "resolved";
    $("case-deescalate").hidden = !(escalated && can("support.escalations"));
    $("case-resolve").hidden = !mayAct || c.status === "resolved";
    $("case-resolution").hidden = $("case-resolve").hidden;
    const sel = $("case-resolution");
    sel.replaceChildren();
    for (const [k, label] of Object.entries(STR[lang].resolutions)) sel.append(Object.assign(el("option", label), { value: k }));

    // M11-A: an APPEAL is decided only by upholding or lifting the restriction it concerns —
    // by a safety lead who did not apply it (the server refuses anyone else).
    const isAppeal = c.category === "appeal";
    $("appeal-panel").hidden = !isAppeal;
    if (isAppeal) {
      $("case-resolve").hidden = true;
      $("case-resolution").hidden = true;
      $("case-escalate").hidden = true;
      $("case-deescalate").hidden = true;
      const f = $("appeal-facts");
      f.replaceChildren();
      const r = c.restriction || {};
      const fact2 = (k, v) => { f.append(el("dt", t(k)), el("dd", v ?? "—")); };
      fact2("enfKind", STR[lang].enfKinds[r.kind]);
      fact2("enfCategory", STR[lang].enfCategories[r.category]);
      fact2("enfUntil", r.expires_at ? new Date(r.expires_at).toLocaleDateString(lang === "fr" ? "fr-CA" : "en-CA") : t("enfNoEnd"));
      fact2("enfAppliedBy", r.applied_by);
      fact2("enfRationale", r.rationale);
      const open = c.status !== "resolved" && can("support.escalations");
      $("appeal-uphold").hidden = !open;
      $("appeal-lift").hidden = !open;
      // CR-060: the owner, working alone, may decide an appeal on its own restriction; the server records it as NOT
      // independent. Said before the decision, from the server's own `applied_by_me` — never inferred here.
      $("appeal-self").hidden = !(open && r.applied_by_me === true);
    }

    // Data-rights steps, on a data_rights case only. Each control shows only if the role may take it.
    const rights = c.category === "data_rights" && c.status !== "resolved";
    $("rights-panel").hidden = !rights;
    if (rights) {
      $("rights-verify").hidden = !can("data_rights.identity_verified");
      $("rights-export").hidden = !can("data_rights.request_export");
      $("rights-delete").hidden = !can("data_rights.request_deletion");
      $("rights-link").hidden = !can("data_rights.issue_export_link");
      $("rights-result").textContent = "";
    }
  }

  async function rightsStep(body, show) {
    $("case-error").textContent = "";
    try { $("rights-result").textContent = show(await sup({ ...body, case_id: currentCase.case_id })); }
    // Shown beside the step that was refused (found in a browser check, 2026-11-26: the case-level alert sat
    // off-screen below the reply form, so a refused export looked like nothing happened).
    catch (e) { $("rights-result").textContent = errorCopy(e); }
  }
  $("rights-verify").addEventListener("click", () => rightsStep(
    { action: "verify_identity", method: $("rights-method").value, evidence_ref: $("rights-evidence").value },
    (r) => { $("rights-verification").value = r.verification_id || ""; return t("rightsVerified"); }));
  $("rights-export").addEventListener("click", () => rightsStep(
    { action: "export_request", verification_id: $("rights-verification").value.trim() },
    (r) => { $("rights-request").value = r.request_id || ""; return t("rightsRequested"); }));
  $("rights-delete").addEventListener("click", () => {
    if (!window.confirm(t("rightsDeleteConfirm"))) return;
    rightsStep({ action: "request_deletion", verification_id: $("rights-verification").value.trim() },
               () => t("rightsRequested"));
  });
  // The link is shown once and never stored here: it is a credential to the person's own data.
  $("rights-link").addEventListener("click", () => rightsStep(
    { action: "export_link", request_id: $("rights-request").value.trim() },
    (r) => r.url ? `${t("rightsLinkIssued")} ${r.url}` : t("rightsLinkNone")));

  // ------------------------------------------------------------- photo review (CR-066, 2026-11-28)
  // Owner only. The queue and every decision are AUDITED server-side. Each image is a signed link that expires in five
  // minutes; nothing is stored by the page, and a name is placed with textContent only.
  $("nav-photos").addEventListener("click", async () => { show("photos"); await loadPhotos(); });
  $("photos-refresh").addEventListener("click", () => loadPhotos());
  async function loadPhotos() {
    $("photos-error").textContent = "";
    try {
      const r = await call({ action: "queue" }, "admin-media");
      renderPhotos(r.photos || [], r.waiting || 0);
    } catch (e) { $("photos-error").textContent = errorCopy(e); }
  }
  function renderPhotos(photos, waiting) {
    const list = $("photos-list");
    list.replaceChildren();
    $("photos-empty").hidden = photos.length > 0;
    $("photos-count").textContent = photos.length ? t("photosWaiting").replace("{n}", String(waiting)) : "";
    for (const ph of photos) {
      const name = ph.display_name || t("photosNoName");
      const li = el("li", null, "photo-card");
      const fig = el("figure");
      if (ph.url) {
        const img = document.createElement("img");
        img.src = ph.url;
        img.alt = t("photosAlt").replace("{name}", name).replace("{n}", String((ph.position ?? 0) + 1));
        img.referrerPolicy = "no-referrer";
        img.loading = "lazy";
        fig.append(img);
      } else {
        fig.append(el("p", t("photosNoImage"), "hint"));
      }
      // 0127: a PRIVATE Secret Spark is reviewed by the same rule, and says so — it is never a public profile photo.
      fig.append(el("figcaption", ph.kind === "secret_spark"
        ? `${name} · ${t("photosSecretSpark")} · ${fmtDate(ph.uploaded_at)}`
        : `${name} · ${t("photosSlot")} ${(ph.position ?? 0) + 1} · ${fmtDate(ph.uploaded_at)}` +
          // 0129 (CR-070): published automatically, then reported — it is visible now; Reject takes it down.
          (ph.rereview ? ` · ${t("photosRereview")}` : "")));
      li.append(fig);
      const approve = el("button", t("photosApprove"), "primary");
      approve.type = "button";
      approve.setAttribute("aria-label", t("photosApprove") + ": " + name);
      approve.addEventListener("click", () => decidePhoto(ph, true, null, name));
      const reasonId = "photo-reason-" + ph.photo_id;
      const label = el("label", t("photosReason"));
      label.htmlFor = reasonId;
      const reason = document.createElement("input");
      reason.type = "text"; reason.id = reasonId; reason.maxLength = 300;
      const reject = el("button", t("photosReject"));
      reject.type = "button";
      reject.setAttribute("aria-label", t("photosReject") + ": " + name);
      reject.addEventListener("click", () => {
        if (!reason.value.trim()) { $("photos-error").textContent = t("photosReasonNeeded"); reason.focus(); return; }
        if (!window.confirm(t("photosRejectConfirm"))) return;
        decidePhoto(ph, false, reason.value, name);
      });
      const actions = el("div", null, "actions");
      actions.append(approve);
      li.append(actions, label, reason, el("div", null, "actions"));
      li.lastChild.append(reject);
      list.append(li);
    }
  }
  async function decidePhoto(ph, approve, reason, name) {
    $("photos-error").textContent = "";
    $("photos-result").textContent = "";
    try {
      const r = await call({ action: "decide", photo_id: ph.photo_id, approve,
                             ...(reason ? { reason } : {}) }, "admin-media");
      $("photos-result").textContent = (approve ? t("photosApproved") : t("photosRejected")).replace("{name}", name) +
        (!approve && r.object === "failed" ? " " + t("photosDeleteFailed") : "");
      await loadPhotos();
    } catch (e) { $("photos-error").textContent = errorCopy(e); }
  }

  // ------------------------------------------------------------- video verification (CR-085, 2026-12-11)
  // Owner only. Compare the guided capture with the person's APPROVED photos, in the order the prompts were asked.
  // Every link is signed and short-lived; nothing is stored by the page; a name is placed with textContent only.
  // EVERY decision deletes the capture. A synthetic DEV capture says so.
  $("nav-verify").addEventListener("click", async () => { show("verify"); await loadVerify(); });
  $("verify-refresh").addEventListener("click", () => loadVerify());
  const VERIFY_REASONS = ["face_not_visible", "not_matching", "prompts_not_followed", "poor_quality", "other"];
  async function loadVerify() {
    $("verify-error").textContent = "";
    try {
      const r = await call({ action: "queue" }, "admin-verification");
      renderVerify(r.attempts || []);
      const lib = await call({ action: "library" }, "admin-verification");
      renderLibrary(lib.captures || []);
    } catch (e) { $("verify-error").textContent = errorCopy(e); }
  }
  // CR-087: every KEPT capture part, each with whether the person allows it for AI training.
  function renderLibrary(items) {
    const tbody = $("verify-library").querySelector("tbody");
    tbody.replaceChildren();
    $("verify-library").hidden = items.length === 0;
    $("verify-library-empty").hidden = items.length > 0;
    for (const c of items) {
      const tr = document.createElement("tr");
      const link = el("a", t(c.part === "video" ? "verifyPartVideo" : "verifyPartSelfie"));
      if (c.url) { link.href = c.url; link.target = "_blank"; link.rel = "noopener noreferrer"; }
      const cells = [c.display_name || t("photosNoName"), null, fmtDate(c.captured_at), t("verifyState_" + c.attempt_state),
                     c.training_allowed ? t("verifyTrainingAllowed") : t("verifyTrainingNotAllowed")];
      cells.forEach((v, i) => { const td = document.createElement("td"); if (i === 1) td.append(link); else td.textContent = v; tr.append(td); });
      tbody.append(tr);
    }
  }
  function media(url, type, alt) {
    if (!url) return el("p", t("photosNoImage"), "hint");
    const m = document.createElement(type === "video/mp4" ? "video" : "img");
    m.src = url;
    if (type === "video/mp4") { m.controls = true; m.muted = true; m.setAttribute("aria-label", alt); }
    else { m.alt = alt; m.referrerPolicy = "no-referrer"; }
    return m;
  }
  function renderVerify(attempts) {
    const list = $("verify-list");
    list.replaceChildren();
    $("verify-empty").hidden = attempts.length > 0;
    for (const a of attempts) {
      const name = a.display_name || t("photosNoName");
      const li = el("li", null, "photo-card");
      const cap = el("figure");
      cap.append(media(a.capture_url, a.content_type, t("verifyCaptureAlt").replace("{name}", name)));
      cap.append(el("figcaption", `${name} · ${t("verifyPrompts")}: ${(a.prompts || []).map((p) => t("verifyPrompt_" + p)).join(" → ")}` +
        ` · ${fmtDate(a.captured_at)}` + (a.synthetic ? ` · ${t("verifySynthetic")}` : "")));
      li.append(cap);
      // CR-086: the automatically taken selfie, beside the video.
      if (a.selfie_url) {
        const sf = el("figure");
        sf.append(media(a.selfie_url, "image/png", t("verifySelfieAlt").replace("{name}", name)));
        sf.append(el("figcaption", t("verifySelfie")));
        li.append(sf);
      }
      // CR-087: the person's AI-training permission, as a word (never colour alone).
      li.append(el("p", a.training_allowed ? t("verifyTrainingAllowed") : t("verifyTrainingNotAllowed"), "hint"));
      const refs = el("div", null, "actions");
      (a.reference_urls || []).forEach((u, i) =>
        refs.append(media(u, "image/jpeg", t("verifyReferenceAlt").replace("{name}", name).replace("{n}", String(i + 1)))));
      li.append(el("p", t("verifyReferences"), "hint"), refs);
      const approve = el("button", t("verifyApprove"), "primary");
      approve.type = "button";
      approve.setAttribute("aria-label", t("verifyApprove") + ": " + name);
      approve.addEventListener("click", () => decideVerify(a, true, null, name));
      const reasonId = "verify-reason-" + a.attempt_id;
      const label = el("label", t("verifyReason"));
      label.htmlFor = reasonId;
      const reason = document.createElement("select");
      reason.id = reasonId;
      reason.append(el("option", t("verifyReasonPick")));
      reason.firstChild.value = "";
      for (const code of VERIFY_REASONS) { const o = el("option", t("verifyReason_" + code)); o.value = code; reason.append(o); }
      const reject = el("button", t("verifyReject"));
      reject.type = "button";
      reject.setAttribute("aria-label", t("verifyReject") + ": " + name);
      reject.addEventListener("click", () => {
        if (!reason.value) { $("verify-error").textContent = t("verifyReasonNeeded"); reason.focus(); return; }
        decideVerify(a, false, reason.value, name);
      });
      const actions = el("div", null, "actions");
      actions.append(approve);
      const rejectRow = el("div", null, "actions");
      rejectRow.append(reject);
      li.append(actions, label, reason, rejectRow);
      list.append(li);
    }
  }
  async function decideVerify(a, approve, reason, name) {
    $("verify-error").textContent = "";
    $("verify-result").textContent = "";
    try {
      const r = await call({ action: "decide", attempt_id: a.attempt_id, approve, ...(reason ? { reason } : {}) },
                           "admin-verification");
      $("verify-result").textContent = (approve ? t("verifyApproved") : t("verifyRejected")).replace("{name}", name);
      await loadVerify();
    } catch (e) { $("verify-error").textContent = errorCopy(e); }
  }

  // ------------------------------------------------------------- users (CR-062, 2026-11-27)
  // Owner only. Every search and every record opened is AUDITED server-side with the reason typed here. Values are
  // placed with textContent only. Nothing here is stored by the page.
  const fmtDate = (v) => v ? new Date(v).toLocaleString(lang === "fr" ? "fr-CA" : "en-CA") : t("none");
  const yn = (b) => b ? t("yes") : t("no");
  function facts(dl, pairs) {
    dl.replaceChildren();
    for (const [k, v] of pairs) {
      dl.append(el("dt", t(k)));
      dl.append(el("dd", v === null || v === undefined || v === "" ? t("none") : v));
    }
  }
  $("nav-users").addEventListener("click", () => { show("users"); });
  // One renderer for search results and the full list: Edit opens the record; Delete is offered ONLY on a synthetic
  // test account (the server refuses anything else, and outside DEV).
  let listOffset = null;   // null = showing search results; a number = showing the full list from that offset
  // The full list's sort (server-side, so it spans every page). Clicking a header sorts by it; clicking again flips.
  let listSort = "created", listDir = "desc";
  function renderSortHeaders() {
    for (const [key, label] of [["login", "colLogin"], ["created", "colCreated"]]) {
      const b = $("sort-" + key), th = $("th-" + key);
      const active = listOffset !== null && listSort === key;
      b.replaceChildren(el("span", t(label)), el("span", active ? (listDir === "asc" ? " ▲" : " ▼") : " ⇅", "arrow"));
      b.setAttribute("aria-label", t(label) + ": " + t(active ? (listDir === "asc" ? "sortAsc" : "sortDesc") : "sortNone"));
      if (active) th.setAttribute("aria-sort", listDir === "asc" ? "ascending" : "descending");
      else th.removeAttribute("aria-sort");
    }
  }
  for (const key of ["login", "created"]) {
    $("sort-" + key).addEventListener("click", () => {
      if (listOffset !== null && listSort === key) listDir = listDir === "asc" ? "desc" : "asc";
      else { listSort = key; listDir = key === "created" ? "desc" : "asc"; }
      loadAll(0);
    });
  }
  function renderUsers(users) {
    const tbody = $("users-table").querySelector("tbody");
    tbody.replaceChildren();
    $("users-empty").textContent = t("usersNone");
    $("users-empty").hidden = users.length > 0;
    $("users-table").hidden = users.length === 0;
    for (const u of users) {
      const label = u.display_name || u.email || u.user_id;
      const tr = el("tr");
      tr.append(el("td", u.display_name || t("none")));
      tr.append(el("td", u.email || (u.phone ? "+" + u.phone : t("none"))));
      tr.append(el("td", u.jurisdiction_code));
      tr.append(el("td", map("ageStates")[u.age_eligibility_state] || u.age_eligibility_state));
      tr.append(el("td", fmtDate(u.created_at)));
      const act = el("td", null, "actions");
      const edit = el("button", t("userEdit"));
      edit.type = "button";
      edit.setAttribute("aria-label", t("userEdit") + ": " + label);
      edit.addEventListener("click", () => openUser(u.user_id));
      act.append(edit);
      if (u.test_account && can("users.delete")) {
        const del = el("button", t("userDeleteRow"));
        del.type = "button";
        del.setAttribute("aria-label", t("userDeleteRow") + ": " + label);
        del.addEventListener("click", () => deleteRow(u, label));
        act.append(del);
      } else if (!u.test_account) {
        act.append(el("span", t("userRealAccount"), "hint"));
      }
      tr.append(act);
      tbody.append(tr);
    }
  }
  async function deleteRow(u, label) {
    $("users-error").textContent = "";
    if (!window.confirm(t("userDeleteConfirm") + "\n\n" + label)) return;
    try {
      await call({ action: "delete_test_account", user_id: u.user_id, reason: $("users-reason").value }, "admin-users");
      if (listOffset !== null) await loadAll(listOffset);
      else $("users-form").requestSubmit();
    } catch (e) { $("users-error").textContent = errorCopy(e); }
  }
  async function loadAll(offset) {
    $("users-error").textContent = "";
    try {
      const r = await call({ action: "list", offset, sort: listSort, dir: listDir,
                             reason: $("users-reason").value }, "admin-users");
      listOffset = r.offset;
      renderSortHeaders();
      renderUsers(r.users);
      const from = r.users.length ? r.offset + 1 : 0, to = r.offset + r.users.length;
      $("users-page").textContent = t("usersPage").replace("{from}", from).replace("{to}", to)
        .replace("{total}", r.total);
      $("users-page").hidden = false;
      $("users-pager").hidden = false;
      $("users-prev").disabled = r.offset === 0;
      $("users-next").disabled = to >= r.total;
    } catch (e) { $("users-error").textContent = errorCopy(e); }
  }
  $("users-all").addEventListener("click", () => loadAll(0));
  $("users-prev").addEventListener("click", () => loadAll(Math.max(0, (listOffset || 0) - 50)));
  $("users-next").addEventListener("click", () => loadAll((listOffset || 0) + 50));
  $("users-form").addEventListener("submit", async (ev) => {
    ev.preventDefault();
    $("users-error").textContent = "";
    try {
      const { users } = await call({ action: "search", query: $("users-query").value,
                                     reason: $("users-reason").value }, "admin-users");
      listOffset = null;
      renderSortHeaders();
      $("users-page").hidden = true;
      $("users-pager").hidden = true;
      renderUsers(users);
    } catch (e) { $("users-error").textContent = errorCopy(e); }
  });

  async function openUser(id) {
    $("users-error").textContent = "";
    try {
      const r = await call({ action: "record", user_id: id, reason: $("users-reason").value }, "admin-users");
      currentUser = Object.assign(r.user, { dev_delete: r.dev_test_delete_available === true });
      $("user-result").textContent = "";
      $("user-error").textContent = "";
      show("user");
      renderUser(currentUser);
    } catch (e) { $("users-error").textContent = errorCopy(e); }
  }

  function renderUser(u) {
    const p = u.profile || {};
    $("user-h").textContent = p.display_name || u.login.email || u.user_id;
    facts($("user-login"), [["factEmail", u.login.email], ["factPhone", u.login.phone ? "+" + u.login.phone : null],
                            ["factLastSignIn", fmtDate(u.login.last_sign_in_at)]]);
    const a = u.account;
    facts($("user-account"), [["factCreated", fmtDate(a.created_at)], ["factLastActive", fmtDate(a.last_active_at)],
                              ["factJurisdiction", a.jurisdiction_code], ["factLanguage", a.locale],
                              ["factAgeState", map("ageStates")[a.age_eligibility_state] || a.age_eligibility_state],
                              ["factAgeBand", a.age_band], ["factVerified", yn(a.account_verified)],
                              ["factTest", yn(u.test_account)]]);
    facts($("user-profile"), [["factName", p.display_name], ["factBio", p.bio],
                              ["factInterests", (p.interests || []).join(", ")]]);
    const photos = $("user-photos");
    photos.replaceChildren();
    for (const ph of u.photos) {
      const li = el("li", `${ph.position} · ${map("photoStates")[ph.state] || ph.state} · ${fmtDate(ph.uploaded_at)} `);
      if (ph.state !== "rejected") {
        const b = el("button", t("userTakeDown"));
        b.type = "button";
        b.addEventListener("click", () => userAction({ action: "reject_photo", photo_id: ph.photo_id }));
        li.append(b);
      }
      photos.append(li);
    }
    if (u.photos.length === 0) photos.append(el("li", t("none")));
    const rs = $("user-restrictions");
    rs.replaceChildren();
    for (const r of u.restrictions) {
      rs.append(el("li", `${(STR[lang].enfKinds || {})[r.kind] || r.kind} · ${(STR[lang].enfCategories || {})[r.category] || r.category} · ` +
                         `${fmtDate(r.effective_from)} → ${r.lifted_at ? t("enfLifted") : (r.expires_at ? fmtDate(r.expires_at) : t("enfNoEnd"))}`));
    }
    if (u.restrictions.length === 0) rs.append(el("li", t("enfNone")));
    const c = u.counts;
    facts($("user-counts"), [["factReportsMade", String(c.reports_made)], ["factReportsReceived", String(c.reports_received)],
                             ["factMatches", String(c.matches)], ["factConnections", String(c.connections)]]);
    const cs = $("user-cases");
    cs.replaceChildren();
    for (const k of u.support_cases) {
      cs.append(el("li", `${(STR[lang].supportCategories || {})[k.category] || k.category} · ` +
                         `${(STR[lang].supportStatuses || {})[k.status] || k.status} · ${fmtDate(k.created_at)}`));
    }
    if (u.support_cases.length === 0) cs.append(el("li", t("none")));
    const sel = $("user-field");
    const was = sel.value;
    sel.replaceChildren();
    for (const [k, label] of Object.entries(map("userFieldNames"))) {
      const o = el("option", label);
      o.value = k;
      sel.append(o);
    }
    if (was) sel.value = was;
    $("user-delete").hidden = !(u.test_account && u.dev_delete && can("users.delete"));
    $("user-delete-real").hidden = u.test_account === true;
  }

  async function userAction(body, after) {
    $("user-error").textContent = "";
    $("user-result").textContent = "";
    try {
      await call(Object.assign({ user_id: currentUser.user_id, reason: $("user-change-reason").value }, body), "admin-users");
      if (after) return after();
      $("user-result").textContent = t("userSaved");
      const r = await call({ action: "record", user_id: currentUser.user_id, reason: $("user-change-reason").value }, "admin-users");
      currentUser = Object.assign(r.user, { dev_delete: r.dev_test_delete_available === true });
      renderUser(currentUser);
      $("user-result").textContent = t("userSaved");
    } catch (e) { $("user-error").textContent = errorCopy(e); }
  }
  $("user-fix").addEventListener("submit", (ev) => {
    ev.preventDefault();
    userAction({ action: "correct", field: $("user-field").value, value: $("user-value").value });
  });
  $("user-age-check").addEventListener("click", () => userAction({ action: "require_age_check" }));
  $("user-delete").addEventListener("click", () => {
    if (!window.confirm(t("userDeleteConfirm"))) return;
    userAction({ action: "delete_test_account" }, () => {
      currentUser = null;
      show("users");
      $("users-error").textContent = "";
      if (listOffset !== null) return loadAll(listOffset);
      $("users-table").hidden = true;
      $("users-empty").hidden = false;
      $("users-empty").textContent = t("userDeleted");
    });
  });
  $("user-back").addEventListener("click", () => { currentUser = null; show("users"); });

  async function decideAppeal(lift) {
    await caseAction({ action: "decide_appeal", lift, reason: $("case-reason").value },
                     async () => { $("case-reason").value = ""; await openCase(currentCase.case_id); });
  }
  $("appeal-uphold").addEventListener("click", () => decideAppeal(false));
  $("appeal-lift").addEventListener("click", () => decideAppeal(true));

  async function caseAction(body, after = () => openCase(currentCase.case_id)) {
    $("case-error").textContent = "";
    try { await sup({ ...body, case_id: currentCase.case_id }); await after(); }
    catch (e) { $("case-error").textContent = errorCopy(e); }
  }

  $("case-back").addEventListener("click", async () => { currentCase = null; show("support"); await loadSupport(); });
  $("case-take").addEventListener("click", () => caseAction({ action: "take" }));
  $("case-reply-form").addEventListener("submit", (ev) => {
    ev.preventDefault();
    caseAction({ action: "reply", body: $("case-body").value, wait: $("case-wait").checked },
               async () => { $("case-body").value = ""; $("case-wait").checked = false; await openCase(currentCase.case_id); });
  });
  $("case-note").addEventListener("click", () =>
    caseAction({ action: "note", body: $("case-body").value },
               async () => { $("case-body").value = ""; await openCase(currentCase.case_id); }));
  $("case-escalate").addEventListener("click", () =>
    caseAction({ action: "escalate", reason: $("case-reason").value },
               async () => { $("case-reason").value = ""; await openCase(currentCase.case_id); }));
  $("case-deescalate").addEventListener("click", () =>
    caseAction({ action: "deescalate", reason: $("case-reason").value },
               async () => { $("case-reason").value = ""; await openCase(currentCase.case_id); }));
  $("case-resolve").addEventListener("click", () =>
    caseAction({ action: "resolve", resolution: $("case-resolution").value }));

  // STATES AND COUNTS ONLY — the server returns a fixed key set; reading it is audited.
  $("case-diag").addEventListener("click", async () => {
    $("case-error").textContent = "";
    try {
      const { diagnostics } = await sup({ action: "diagnostics", case_id: currentCase.case_id });
      const dl = $("case-diagnostics");
      dl.replaceChildren();
      const flat = (o, prefix = "") => Object.entries(o).forEach(([k, v]) => {
        if (v && typeof v === "object" && !Array.isArray(v)) flat(v, `${prefix}${k}.`);
        else dl.append(el("dt", `${prefix}${k}`), el("dd", Array.isArray(v) ? (v.join(", ") || "—") : String(v ?? "—")));
      });
      flat(diagnostics);
      dl.hidden = false;
    } catch (e) { $("case-error").textContent = errorCopy(e); }
  });

  $("case-resources").addEventListener("click", async () => {
    $("case-error").textContent = "";
    try {
      const { resources } = await sup({ action: "resources", case_id: currentCase.case_id });
      const ul = $("case-resource-list");
      ul.replaceChildren();
      for (const r of resources) {
        const name = lang === "fr" ? (r.name_fr || r.name_en) : r.name_en;
        ul.append(el("li", [name, r.phone, r.sms ? `SMS ${r.sms}` : null, r.url, `(${r.status})`].filter(Boolean).join(" · ")));
      }
      if (!resources.length) ul.append(el("li", t("noResources")));
      ul.hidden = false;
    } catch (e) { $("case-error").textContent = errorCopy(e); }
  });

  if (!CFG.url || !CFG.publishableKey) {
    document.body.prepend(el("p", "Missing config.local.js — run tests/hosted/admin_dev.py --config", "error"));
  }
  applyStrings();
  show("signin");
})();
