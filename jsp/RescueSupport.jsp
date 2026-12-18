<!DOCTYPE html>
<%@ page import="java.util.*, com.util.*, com.beans.*"%>
<%
int submitType = request.getAttribute("submitType") == null ? SubmitType.SEARCH : Integer.parseInt(request.getAttribute("submitType").toString().trim());
SearchBean _searchBean = new SearchBean();
Object _rawBeanObj = request.getAttribute("_recordBean");
if (_rawBeanObj instanceof SearchBean) {
    _searchBean = (SearchBean) _rawBeanObj;
    request.removeAttribute("_recordBean");
}
String _boot = "{\"ok\":false,\"error\":\"Rescue board did not load\"}";
if (_searchBean.getTransMap() != null && _searchBean.getTransMap().get("bootstrapJson") != null)
    _boot = _searchBean.getTransMap().get("bootstrapJson").toString();
_boot = _boot.replace("<", "\\u003c");
%>
<jsp:useBean id="_recordBean" class="com.beans.RescueSupport" scope="request" />
<%@ include file="includeHeader.jsp"%>
<style>
.rs-page{font-family:var(--font);color:var(--text);max-width:1280px}
.rs-top{display:flex;align-items:flex-start;justify-content:space-between;gap:12px;flex-wrap:wrap;margin-bottom:12px}
.rs-top h2{font-family:var(--font-disp);font-weight:700;font-size:24px;letter-spacing:-.015em;margin:0;line-height:1.1}
.rs-sub{color:var(--text-light);font-size:13px;margin-top:4px}
.rs-actions{display:flex;gap:8px;flex-wrap:wrap}
.rs-btn{font-family:var(--font);font-size:13.5px;font-weight:600;border-radius:10px;border:1px solid var(--border);background:#fff;color:var(--text);padding:8px 12px;cursor:pointer}
.rs-btn.primary{background:var(--text);color:#F4F3EE;border-color:var(--text)}
.rs-btn:disabled{opacity:.55;cursor:default}
.rs-strip{display:grid;grid-template-columns:repeat(7,1fr);gap:8px;margin-bottom:10px}
.rs-kpi{background:#fff;border:1px solid var(--border);border-radius:12px;padding:10px 12px;min-width:0}
.rs-kpi .k{font-size:11px;font-weight:600;color:var(--text-light);letter-spacing:.01em}
.rs-kpi .n{font-family:var(--font-disp);font-weight:700;font-size:22px;letter-spacing:-.02em;margin-top:2px}
.rs-kpi.ahead .n{color:var(--status-ok-fg,#15803D)}
.rs-kpi.risk .n{color:var(--status-warn-fg,#B45309)}
.rs-kpi.behind .n{color:var(--status-action-fg,#B91C1C)}
.rs-metrics{display:flex;flex-wrap:wrap;gap:6px;margin-bottom:12px}
.rs-metrics span{background:#fff;border:1px solid var(--border);border-radius:999px;padding:4px 10px;font-size:12px;color:var(--text-muted,#3F424A)}
.rs-grid{display:grid;grid-template-columns:1.45fr .9fr;gap:12px;align-items:start}
.rs-card{background:#fff;border:1px solid var(--border);border-radius:14px;padding:12px 14px;margin-bottom:12px}
.rs-card h3{margin:0 0 10px;font-size:14px;font-weight:700}
.rs-queue{display:flex;flex-direction:column;gap:8px}
.rs-item{border:1px solid var(--border);border-radius:12px;padding:10px 12px;border-left:4px solid var(--border-strong,#CFCDC2)}
.rs-item.p10{border-left-color:#B91C1C}
.rs-item.p20{border-left-color:#C2410C}
.rs-item.p30,.rs-item.p35{border-left-color:#B45309}
.rs-item.p40{border-left-color:#A16207}
.rs-item.p50{border-left-color:#0369A1}
.rs-item.done{opacity:.72}
.rs-row{display:flex;justify-content:space-between;gap:8px;align-items:flex-start;flex-wrap:wrap}
.rs-name{font-weight:700;font-size:15px}
.rs-meta{font-size:12.5px;color:var(--text-muted,#3F424A);line-height:1.45;margin-top:4px}
.rs-pills{display:flex;gap:6px;flex-wrap:wrap;margin-top:6px}
.rs-pill{font-size:11px;font-weight:700;border-radius:999px;padding:2px 8px;background:#F4F3EE;color:var(--text)}
.rs-pill.ok{background:var(--status-ok-bg,#E7F6EE);color:var(--status-ok-fg,#15803D)}
.rs-pill.warn{background:var(--status-warn-bg,#FEF3C7);color:var(--status-warn-fg,#B45309)}
.rs-pill.bad{background:var(--status-action-bg,#FEE2E2);color:var(--status-action-fg,#B91C1C)}
.rs-pill.info{background:var(--status-info-bg,#E0F2FE);color:var(--status-info-fg,#0369A1)}
.rs-cands{display:flex;gap:6px;flex-wrap:wrap;margin-top:8px}
.rs-chip{font-family:var(--font);font-size:12.5px;font-weight:600;border-radius:999px;border:1px solid var(--border);background:#fff;padding:6px 10px;cursor:pointer;text-align:left}
.rs-chip.on{background:var(--text);color:#F4F3EE;border-color:var(--text)}
.rs-issues{display:flex;flex-wrap:wrap;gap:6px}
.rs-field{width:100%;font-family:var(--font);font-size:13px;border:1px solid var(--border);border-radius:10px;padding:8px 10px;margin-top:8px;background:#fff;color:var(--text)}
.rs-alert{border-top:1px solid var(--border);padding:8px 0;font-size:13px}
.rs-alert:first-of-type{border-top:0}
.rs-tablewrap{overflow:auto;border:1px solid var(--border);border-radius:12px;background:#fff}
.rs-tablewrap table{width:100%;border-collapse:collapse;font-size:13px}
.rs-tablewrap th{text-align:left;font-size:12px;font-weight:600;color:var(--text-light);padding:8px;border-bottom:1px solid var(--border);white-space:nowrap}
.rs-tablewrap td{padding:8px;border-bottom:1px solid var(--border);vertical-align:top;white-space:nowrap}
.rs-toast{position:fixed;bottom:16px;right:16px;background:#141519;color:#F4F3EE;border-radius:12px;padding:10px 14px;font-size:13px;max-width:360px;display:none;z-index:50}
.rs-empty{color:var(--text-light);font-size:13px;padding:8px 0}
details.rs-card summary{cursor:pointer;font-weight:700;font-size:14px}
@media (max-width:980px){
  .rs-strip{grid-template-columns:repeat(2,1fr)}
  .rs-grid{grid-template-columns:1fr}
}
</style>

<div class="rs-page">
  <div class="rs-top">
    <div>
      <h2>Rescue Support</h2>
      <div class="rs-sub" id="rsSub">Cortex pace and open road incidents for DNK7.</div>
    </div>
    <div class="rs-actions">
      <button type="button" class="rs-btn" id="rsRefresh">Refresh</button>
      <button type="button" class="rs-btn" id="rsSample">Load Sample DNK7 Snapshot</button>
      <button type="button" class="rs-btn" id="rsRun">Check alerts now</button>
      <button type="button" class="rs-btn primary" id="rsTestSms">Send Test SMS</button>
    </div>
  </div>
  <div class="rs-strip" id="rsStrip"></div>
  <div class="rs-metrics" id="rsMetrics"></div>
  <div class="rs-grid">
    <div>
      <div class="rs-card">
        <h3>Rescue queue</h3>
        <div class="rs-queue" id="rsQueue"></div>
      </div>
      <div class="rs-card">
        <h3>Cortex drivers</h3>
        <input class="rs-field" id="rsFilter" placeholder="Filter by driver, route, or phone" style="margin-top:0;margin-bottom:8px">
        <div class="rs-tablewrap">
          <table>
            <thead>
              <tr>
                <th>Driver</th><th>Match</th><th>Routes</th><th>Phone</th><th>Time left</th>
                <th>Stops</th><th>Deliveries</th><th>Stops/hr</th><th>Last hour</th>
                <th>Last event</th><th>Idle</th><th>RTS</th><th>Risk</th><th>Activity</th>
              </tr>
            </thead>
            <tbody id="rsDrivers"></tbody>
          </table>
        </div>
      </div>
    </div>
    <div>
      <div class="rs-card">
        <h3>Log a road issue</h3>
        <select class="rs-field" id="rsWho" style="margin-top:0"></select>
        <div class="rs-issues" id="rsIssues" style="margin-top:8px"></div>
        <textarea class="rs-field" id="rsNotes" rows="2" placeholder="Notes for dispatch (optional)"></textarea>
        <button type="button" class="rs-btn primary" id="rsLog" style="margin-top:8px">Add to Incident + queue</button>
      </div>
      <div class="rs-card">
        <h3>Alerts</h3>
        <div id="rsAlerts"></div>
      </div>
      <details class="rs-card">
        <summary>Cortex import</summary>
        <p class="rs-sub">Paste JSON or CSV, or upload a file. Live sync posts JSON to <code>/api/ingest/cortex-snapshot</code> with header <code>X-INGEST-KEY</code>.</p>
        <textarea class="rs-field" id="rsPaste" rows="5" placeholder='{"serviceArea":"DNK7 - Middlesex","drivers":[...]}'></textarea>
        <input class="rs-field" id="rsFile" type="file" accept=".json,.csv,.txt,application/json,text/csv">
        <button type="button" class="rs-btn" id="rsImport" style="margin-top:8px">Import snapshot</button>
      </details>
      <details class="rs-card" open>
        <summary>Alert schedule and SMS</summary>
        <label class="rs-sub" for="rsInterval">Check every (minutes, 10–60)</label>
        <input class="rs-field" id="rsInterval" type="number" min="10" max="60" style="margin-top:4px">
        <div style="display:flex;gap:8px">
          <div style="flex:1">
            <label class="rs-sub" for="rsStart">Start hour</label>
            <input class="rs-field" id="rsStart" type="number" min="0" max="23">
          </div>
          <div style="flex:1">
            <label class="rs-sub" for="rsEnd">End hour</label>
            <input class="rs-field" id="rsEnd" type="number" min="0" max="23">
          </div>
        </div>
        <label class="rs-sub" for="rsIdle">Idle threshold (minutes)</label>
        <input class="rs-field" id="rsIdle" type="number" min="5" max="180">
        <label class="rs-sub" for="rsTestNum">Test SMS number</label>
        <input class="rs-field" id="rsTestNum" inputmode="tel">
        <label class="rs-sub" for="rsAlertNum">Alert SMS number</label>
        <input class="rs-field" id="rsAlertNum" inputmode="tel">
        <label class="rs-sub" style="display:flex;gap:8px;align-items:center;margin-top:8px">
          <input type="checkbox" id="rsSmsOn" checked> Send SMS when a new alert is created
        </label>
        <button type="button" class="rs-btn" id="rsSaveCfg" style="margin-top:8px">Save schedule</button>
        <p class="rs-sub">Hours use America/New_York. The end hour is exclusive. Default test line is 9082960064. Without Twilio credentials, SMS stays in dry-run and is only logged.</p>
      </details>
    </div>
  </div>
</div>
<div class="rs-toast" id="rsToast"></div>
<script id="rsBoot" type="application/json"><%=_boot%></script>
<script>
(function(){
  var ISSUES = ["Phone Not Working","Cables/Charger Not Working","Van Stuck / Needs Tow","Flat Tire","Other"];
  var state = {};
  try { state = JSON.parse(document.getElementById("rsBoot").textContent || "{}"); } catch (e) { state = {ok:false, error:"Board data was not valid JSON"}; }
  var issue = ISSUES[0];
  var busy = false;

  function esc(s){
    return String(s == null ? "" : s).replace(/[&<>"']/g, function(c){
      return {"&":"&amp;","<":"&lt;",">":"&gt;","\"":"&quot;","'":"&#39;"}[c];
    });
  }
  function toast(msg){
    var el = document.getElementById("rsToast");
    el.textContent = msg || "";
    el.style.display = msg ? "block" : "none";
    if (msg) setTimeout(function(){ el.style.display = "none"; }, 6000);
  }
  function pill(text, kind){
    if (!text) return "";
    return '<span class="rs-pill ' + (kind || "") + '">' + esc(text) + "</span>";
  }
  function riskKind(risk){
    if (risk === "Ahead") return "ok";
    if (risk === "At Risk") return "warn";
    if (risk === "Behind") return "bad";
    return "";
  }
  function post(extra){
    var p = new URLSearchParams();
    p.set("submitType", "10");
    p.set("controller", "RescueSupport");
    var ent = document.getElementById("entityID");
    var user = document.getElementById("loginUser");
    p.set("entityID", ent ? ent.value : "");
    p.set("loginUser", user ? user.value : "");
    Object.keys(extra || {}).forEach(function(k){ p.set(k, extra[k] == null ? "" : String(extra[k])); });
    return fetch((window.MVPX_CTX || "") + "/servlet/MVPGServlet", {
      method: "POST",
      headers: {"Content-Type": "application/x-www-form-urlencoded;charset=UTF-8"},
      body: p.toString()
    }).then(function(r){ return r.json(); });
  }
  function run(extra){
    if (busy) return;
    busy = true;
    post(extra).then(function(data){
      busy = false;
      if (!data || data.ok === false) { toast((data && data.error) || "Request failed"); return; }
      state = data;
      render();
    }).catch(function(){ busy = false; toast("The rescue board could not reach MVPx"); });
  }

  function render(opts){
    var s = state.summary || {};
    var cfg = state.config || {};
    document.getElementById("rsSub").textContent = (s.serviceArea || "DNK7") + (s.capturedAt ? " · captured " + s.capturedAt : " · no Cortex snapshot yet") + (s.source ? " · " + s.source : "");
    document.getElementById("rsTestSms").textContent = "Send Test SMS to " + (cfg.testSms || "9082960064");
    var kpis = [
      ["Active DAs", s.activeDas || 0, ""],
      ["Ahead", s.ahead || 0, "ahead"],
      ["At Risk", s.atRisk || 0, "risk"],
      ["Behind", s.behind || 0, "behind"],
      ["Inactive", s.inactive || 0, ""],
      ["Open road incidents", s.openIncidents || 0, "behind"],
      ["Unacknowledged alerts", s.unacknowledged || 0, "risk"]
    ];
    document.getElementById("rsStrip").innerHTML = kpis.map(function(k){
      return '<div class="rs-kpi ' + k[2] + '"><div class="k">' + esc(k[0]) + '</div><div class="n">' + esc(k[1]) + "</div></div>";
    }).join("");
    var bits = [];
    function add(label, val){ if (val !== undefined && val !== null && val !== "") bits.push("<span>" + esc(label) + " " + esc(val) + "</span>"); }
    add("Total DAs", s.totalDas);
    add("On break", s.onBreak);
    add("No breaks taken", s.noBreaksTaken);
    add("Stops", (s.stopsPct || 0) + "%");
    add("Packages", (s.packagesPct || 0) + "%");
    add("Attempt success", (s.attemptSuccessPct || 0) + "%");
    add("Remaining pkgs", s.remainingPackages);
    add("Reattemptable", s.reattemptablePackages);
    add("Undeliverable", s.undeliverablePackages);
    add("Missing", s.missingPackages);
    add("RTS", s.rtsPackages);
    document.getElementById("rsMetrics").innerHTML = bits.join("");

    var queue = state.queue || [];
    if (!queue.length) {
      document.getElementById("rsQueue").innerHTML = '<div class="rs-empty">No open rescues. Load the sample snapshot or log a road issue.</div>';
    } else {
      document.getElementById("rsQueue").innerHTML = queue.map(function(item){
        var pri = item.priority || 80;
        var bucket = pri <= 10 ? "p10" : pri <= 20 ? "p20" : pri <= 35 ? "p35" : pri <= 40 ? "p40" : pri <= 50 ? "p50" : "";
        var cands = (item.candidates || []).map(function(c){
          return '<button type="button" class="rs-chip" data-act="dispatch" data-case="' + esc(item.id) + '" data-emp="' + esc(c.employeeId) + '" data-name="' + esc(c.name) + '">Dispatch ' + esc(c.name) + (c.routeIds ? " · " + esc(c.routeIds) : "") + "<br><span style=\"font-weight:500\">" + esc(c.reason) + "</span></button>";
        }).join("");
        var stops = item.stopsTotal ? (item.stopsDone + "/" + item.stopsTotal) : "";
        var dels = item.deliveriesTotal ? (item.deliveriesDone + "/" + item.deliveriesTotal) : "";
        return '<article class="rs-item ' + bucket + (item.status === "Resolved" ? " done" : "") + '">'
          + '<div class="rs-row"><div><div class="rs-name">' + esc(item.driverName || "Unmatched DA") + "</div>"
          + '<div class="rs-meta">' + esc(item.issueType || "") + (item.notes ? " — " + esc(item.notes) : "") + "</div>"
          + '<div class="rs-meta">' + [item.routeIds, stops ? (stops + " stops") : "", dels ? (dels + " deliveries") : "", item.avgStopsPerHour ? (item.avgStopsPerHour + " stops/hr") : "", item.stopsLastHour ? (item.stopsLastHour + " last hour") : "", item.timeLeft ? (item.timeLeft + " left") : "", item.phone, item.lastEvent, item.idleSince, item.projectedRts ? ("RTS " + item.projectedRts) : ""].filter(Boolean).map(esc).join(" · ") + "</div>"
          + '<div class="rs-pills">' + pill(item.risk, riskKind(item.risk)) + pill(item.activity, item.activity === "Inactive" ? "bad" : "info") + pill(item.status, item.status === "Resolved" ? "ok" : item.status === "Rescue Dispatched" ? "info" : "warn") + pill(item.matchMethod ? ("match " + item.matchMethod) : "") + pill(item.source === "incident" ? "Incident" : "Cortex", "info") + "</div></div>"
          + '<div class="rs-actions">'
          + (item.status !== "Open" ? '<button type="button" class="rs-btn" data-act="status" data-case="' + esc(item.id) + '" data-status="Open">Reopen</button>' : "")
          + (item.status !== "Resolved" ? '<button type="button" class="rs-btn" data-act="status" data-case="' + esc(item.id) + '" data-status="Resolved">Resolve</button>' : "")
          + "</div></div>"
          + (cands ? '<div class="rs-cands">' + cands + "</div>" : "")
          + "</article>";
      }).join("");
    }

    var q = (document.getElementById("rsFilter").value || "").toLowerCase();
    var drivers = (state.drivers || []).filter(function(d){
      if (!q) return true;
      return (d.driverName + " " + d.routeIds + " " + d.phone + " " + d.transporterId).toLowerCase().indexOf(q) >= 0;
    });
    document.getElementById("rsDrivers").innerHTML = drivers.length ? drivers.map(function(d){
      return "<tr><td>" + esc(d.driverName) + "</td><td>" + esc(d.matchMethod || "unmatched") + "</td><td>" + esc(d.routeIds) + "</td><td>" + esc(d.phone) + "</td><td>" + esc(d.timeLeft) + "</td><td>" + esc(d.stopsDone) + "/" + esc(d.stopsTotal) + "</td><td>" + esc(d.deliveriesDone) + "/" + esc(d.deliveriesTotal) + "</td><td>" + esc(d.avgStopsPerHour) + "</td><td>" + esc(d.stopsLastHour) + "</td><td>" + esc(d.lastEvent) + "</td><td>" + esc(d.idleSince || "") + "</td><td>" + esc(d.projectedRts) + "</td><td>" + esc(d.risk) + "</td><td>" + esc(d.activity) + "</td></tr>";
    }).join("") : '<tr><td colspan="14" class="rs-empty">No drivers in the latest snapshot.</td></tr>';

    var who = document.getElementById("rsWho");
    var current = who.value;
    var opts = '<option value="">Choose a DA</option>';
    (state.employees || []).forEach(function(e){ opts += '<option value="e:' + esc(e.id) + '">' + esc(e.name) + "</option>"; });
    (state.drivers || []).forEach(function(d){
      if (d.employeeId) return;
      opts += '<option value="n:' + esc(d.driverName) + '">' + esc(d.driverName) + " (unmatched Cortex)</option>";
    });
    who.innerHTML = opts;
    if (current) who.value = current;
    document.getElementById("rsIssues").innerHTML = ISSUES.map(function(name){
      return '<button type="button" class="rs-chip' + (name === issue ? " on" : "") + '" data-issue="' + esc(name) + '">' + esc(name) + "</button>";
    }).join("");

    var alerts = state.alerts || [];
    document.getElementById("rsAlerts").innerHTML = alerts.length ? alerts.map(function(a){
      var actions = a.state === "Active"
        ? '<button type="button" class="rs-btn" data-act="ack" data-alert="' + esc(a.id) + '">Acknowledge</button> <button type="button" class="rs-btn" data-act="resolveAlert" data-alert="' + esc(a.id) + '">Resolve</button>'
        : (a.state === "Acknowledged" ? '<button type="button" class="rs-btn" data-act="resolveAlert" data-alert="' + esc(a.id) + '">Resolve</button>' : "");
      return '<div class="rs-alert"><div>' + pill(a.severity, a.severity === "urgent" || a.severity === "behind" ? "bad" : "warn") + " " + pill(a.state, a.state === "Active" ? "warn" : "ok") + " " + pill(a.smsStatus) + '</div><div style="margin-top:4px">' + esc(a.message) + '</div><div class="rs-sub">' + esc(a.at) + (a.smsTo ? " · SMS " + esc(a.smsTo) : "") + " " + actions + "</div></div>";
    }).join("") : '<div class="rs-empty">No alerts yet.</div>';

    if (!opts || !opts.keepCfg) {
      document.getElementById("rsInterval").value = cfg.intervalMinutes || 12;
      document.getElementById("rsStart").value = cfg.startHour != null ? cfg.startHour : 6;
      document.getElementById("rsEnd").value = cfg.endHour != null ? cfg.endHour : 22;
      document.getElementById("rsIdle").value = cfg.idleMinutes || 20;
      document.getElementById("rsTestNum").value = cfg.testSms || "9082960064";
      document.getElementById("rsAlertNum").value = cfg.alertSms || "9082960064";
      document.getElementById("rsSmsOn").checked = cfg.smsEnabled !== false;
    }
    if (state.ok === false && state.error) toast(state.error);
  }

  document.getElementById("rsIssues").addEventListener("click", function(ev){
    var btn = ev.target.closest("[data-issue]");
    if (!btn) return;
    issue = btn.getAttribute("data-issue");
    render();
  });
  document.getElementById("rsQueue").addEventListener("click", function(ev){
    var btn = ev.target.closest("[data-act]");
    if (!btn) return;
    var act = btn.getAttribute("data-act");
    if (act === "dispatch") {
      run({requestType:"setStatus", caseId:btn.getAttribute("data-case"), rescueStatus:"Rescue Dispatched", rescueEmployeeId:btn.getAttribute("data-emp") || "", rescueDriverName:btn.getAttribute("data-name") || ""});
    } else if (act === "status") {
      run({requestType:"setStatus", caseId:btn.getAttribute("data-case"), rescueStatus:btn.getAttribute("data-status"), rescueEmployeeId:"", rescueDriverName:""});
    }
  });
  document.getElementById("rsAlerts").addEventListener("click", function(ev){
    var btn = ev.target.closest("[data-act]");
    if (!btn) return;
    var act = btn.getAttribute("data-act");
    run({requestType: act === "ack" ? "ackAlert" : "resolveAlert", alertId: btn.getAttribute("data-alert")});
  });
  document.getElementById("rsRefresh").addEventListener("click", function(){ run({requestType:"refresh"}); });
  document.getElementById("rsSample").addEventListener("click", function(){ run({requestType:"loadSample"}); });
  document.getElementById("rsRun").addEventListener("click", function(){ run({requestType:"runAlerts"}); });
  document.getElementById("rsTestSms").addEventListener("click", function(){
    if (busy) return;
    busy = true;
    post({requestType:"sendTestSms"}).then(function(data){
      busy = false;
      if (!data || data.ok === false) { toast((data && data.error) || "Test SMS failed"); return; }
      state = data;
      render();
      var a = (data.alerts || [])[0];
      toast(a && a.type === "Test" ? (a.smsStatus + ": " + a.message) : "Test SMS recorded");
    }).catch(function(){ busy = false; toast("The rescue board could not reach MVPx"); });
  });
  document.getElementById("rsLog").addEventListener("click", function(){
    run({requestType:"quickIssue", who: document.getElementById("rsWho").value, issueType: issue, notes: document.getElementById("rsNotes").value});
  });
  document.getElementById("rsSaveCfg").addEventListener("click", function(){
    run({requestType:"saveConfig", intervalMinutes: document.getElementById("rsInterval").value, startHour: document.getElementById("rsStart").value, endHour: document.getElementById("rsEnd").value, idleMinutes: document.getElementById("rsIdle").value, testSms: document.getElementById("rsTestNum").value, alertSms: document.getElementById("rsAlertNum").value, smsEnabled: document.getElementById("rsSmsOn").checked ? "1" : "0"});
  });
  document.getElementById("rsFilter").addEventListener("input", function(){ render({keepCfg:true}); });
  document.getElementById("rsFile").addEventListener("change", function(){
    var file = this.files && this.files[0];
    if (!file) return;
    var reader = new FileReader();
    reader.onload = function(){ document.getElementById("rsPaste").value = String(reader.result || ""); };
    reader.readAsText(file);
  });
  document.getElementById("rsImport").addEventListener("click", function(){
    var payload = document.getElementById("rsPaste").value || "";
    var format = payload.trim().charAt(0) === "{" ? "json" : "csv";
    run({requestType:"ingest", payload: payload, format: format});
  });
  render();
})();
</script>
<%@ include file="includeFooter.jsp"%>
