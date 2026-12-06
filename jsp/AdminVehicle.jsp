<!DOCTYPE html>
<%@ page import="java.util.*, java.io.File, com.util.*, com.beans.*, com.tools.ServerUploadPaths"%>
<jsp:useBean id="_errorBean" class="com.beans.ErrorBean" scope="request" />
<jsp:useBean id="_mainUtil" class="com.util.MainUtil" scope="request" />
<%
int submitType = request.getAttribute("submitType") == null ? SubmitType.CREATE : Integer.parseInt(request.getAttribute("submitType").toString().trim());

SearchBean _searchBean = new SearchBean();
Object _rawBeanObj = request.getAttribute("_recordBean");
if (_rawBeanObj instanceof SearchBean) {
    _searchBean = (SearchBean) _rawBeanObj;
    request.removeAttribute("_recordBean");
}
%>
<jsp:useBean id="_recordBean" class="com.beans.AdminVehicle" scope="request" />
<%
String _array[][] = null ;

/* ═══════════════ LIST VIEW (redesigned — MVPx list standard) ═══════════════ */
if (submitType == SubmitType.SEARCH) {
    List dataList = _searchBean.getDataList() == null ? new ArrayList() : _searchBean.getDataList();
    int cntTotal = dataList.size(), cntOper = 0;
    int cntActive = 0, cntInactive = 0, cntRepair = 0;
    Map<String, Integer> tierCnt = new LinkedHashMap<String, Integer>();
    Map<String, Integer> provCnt = new LinkedHashMap<String, Integer>();
    Map<String, Integer> opCnt   = new LinkedHashMap<String, Integer>();
    Map<String, Integer> tierOpCnt = new LinkedHashMap<String, Integer>();
    Map<String, Integer> provOpCnt = new LinkedHashMap<String, Integer>();
    Map<String, Integer> tierGrCnt = new LinkedHashMap<String, Integer>();
    Map<String, Integer> provGrCnt = new LinkedHashMap<String, Integer>();
    Map<String, Integer> tierRpCnt = new LinkedHashMap<String, Integer>();
    Map<String, Integer> provRpCnt = new LinkedHashMap<String, Integer>();
    List<String> tierNames = new ArrayList<String>();
    List<String> provNames = new ArrayList<String>();
    List<String> opNames   = new ArrayList<String>();
    /* [0]=id [1]=num [2]=vin [3]=regExp [4]=odo [5]=odoDate [6]=tireTread
       [7]=oilMi [8]=oilDate [9]=tier [10]=rentStart [11]=rentEnd [12]=daysRented
       [13]=provider [14]=opStatus [15]=sortRentS [16]=sortRentE [17]=status
       [18]=repair [19]=regPdf [20]=roPdf [21]=oilPdf */
    List<String[]> rows = new ArrayList<String[]>();
    for (int i = 0; i < dataList.size(); i++) {
        List r = (List) dataList.get(i);
        String[] c = new String[22];
        for (int j = 0; j < 22 && j < r.size(); j++)
            c[j] = r.get(j) == null ? "" : r.get(j).toString().trim();
        for (int j = 0; j < 22; j++) if (c[j] == null) c[j] = "";
        String op = c[14];
        String pill = "slate";
        if (op.toLowerCase().startsWith("oper")) { pill = "green"; cntOper++; }
        else if (op.toLowerCase().contains("repair") || op.toLowerCase().contains("grounded")) pill = "red";
        if (c[9].length() > 0 && !tierNames.contains(c[9])) tierNames.add(c[9]);
        String provKey = "";
        if (c[13].length() > 0) {
            for (String k : provCnt.keySet()) if (k.equalsIgnoreCase(c[13])) { provKey = k; break; }
            if (provKey.length() == 0) provKey = c[13];
            c[13] = provKey;
        }
        if (c[13].length() > 0 && !provNames.contains(c[13])) provNames.add(c[13]);
        if (op.length() > 0 && !opNames.contains(op)) opNames.add(op);
        if ("Active".equalsIgnoreCase(c[17])) cntActive++; else if (c[17].length() > 0) cntInactive++;
        c[18] = "1".equals(c[18]) ? "1" : "0";
        if ("1".equals(c[18])) cntRepair++;
        if (c[9].length() > 0) tierCnt.put(c[9], tierCnt.get(c[9]) == null ? 1 : tierCnt.get(c[9]) + 1);
        if (c[13].length() > 0) provCnt.put(c[13], provCnt.get(c[13]) == null ? 1 : provCnt.get(c[13]) + 1);
        if (op.length() > 0)   opCnt.put(op,     opCnt.get(op)     == null ? 1 : opCnt.get(op) + 1);
        boolean isOper = op.toLowerCase().startsWith("oper");
        boolean isGrnd = op.toLowerCase().contains("grounded");
        if (isOper && c[9].length() > 0) tierOpCnt.put(c[9], tierOpCnt.get(c[9]) == null ? 1 : tierOpCnt.get(c[9]) + 1);
        if (isOper && c[13].length() > 0) provOpCnt.put(c[13], provOpCnt.get(c[13]) == null ? 1 : provOpCnt.get(c[13]) + 1);
        if (isGrnd && c[9].length() > 0) tierGrCnt.put(c[9], tierGrCnt.get(c[9]) == null ? 1 : tierGrCnt.get(c[9]) + 1);
        if (isGrnd && c[13].length() > 0) provGrCnt.put(c[13], provGrCnt.get(c[13]) == null ? 1 : provGrCnt.get(c[13]) + 1);
        boolean isRep = "1".equals(c[18]);
        if (isRep && c[9].length() > 0) tierRpCnt.put(c[9], tierRpCnt.get(c[9]) == null ? 1 : tierRpCnt.get(c[9]) + 1);
        if (isRep && c[13].length() > 0) provRpCnt.put(c[13], provRpCnt.get(c[13]) == null ? 1 : provRpCnt.get(c[13]) + 1);
        rows.add(c);
    }
    Collections.sort(tierNames);
    Collections.sort(provNames); Collections.sort(opNames);
    int regWarnDays = 30;
    try {
      String _eid = request.getAttribute("entityID") == null ? ""
          : request.getAttribute("entityID").toString().trim();
      if (_eid.length() > 0) {
        String _wv = new com.dataobjects.AdminConfigurationDAO()
            .getPropertyValue("VEHICLE", "REGISTRATION_EXPIRY_WARN_DAYS", _eid);
        if (_wv != null && _wv.trim().matches("\\d+"))
          regWarnDays = Integer.parseInt(_wv.trim());
      }
    } catch (Exception _ex) { /* default 30 */ }
    int insYear = Calendar.getInstance().get(Calendar.YEAR);
    boolean hasIns = false;
    String insHref = "";
    try {
      File _ins = ServerUploadPaths.findInsuranceFile(insYear);
      if (_ins != null && _ins.isFile()) {
        hasIns = true;
        insHref = "../" + ServerUploadPaths.relativeInsurancePath(_ins.getName());
      }
    } catch (Exception _ix) { hasIns = false; }
%>
<%@ include file="includeHeader.jsp"%>
<link rel="stylesheet" href="../jsp/assets/css/mvpx-list.css?v=20260921c">
<script src="../jsp/assets/js/mvpx-list.js?v=20260921c"></script>
<script>var VH_REG_WARN_DAYS = <%=regWarnDays%>;</script>
<style>
/* ══ Vehicles list — sample redesign (CSS only; hooks/layout unchanged) ══ */
.da-wrap{padding:2px 0 48px}
.da-wrap .da-headrow{margin-bottom:10px;align-items:center}
.da-wrap .da-headrow h2{
  margin:0;font-size:22px;font-weight:800;letter-spacing:-.02em;
  color:var(--text,#16202e);
}
.da-wrap .da-headrow .vh-title-row{display:flex;align-items:center;flex-wrap:wrap}
.da-wrap .da-headrow .vh-insbtn{
  font-family:var(--font);
  font-size:13px;font-weight:600;
  color:#444444;
  border:1px solid var(--border,#E4E8F0);
  background:#fff;
  margin-left:12px;
}
.da-wrap .da-headrow .vh-insbtn.has,
.da-wrap .da-headrow button.btn2.vh-insbtn.has{
  background:var(--status-ok-bg,#E7F6EE);
  border-color:var(--status-ok-fg,#15803D);
  color:var(--status-ok-fg,#15803D);
}
.da-wrap .da-headrow .vh-insbtn.has:hover,
.da-wrap .da-headrow button.btn2.vh-insbtn.has:hover{
  background:var(--status-ok-bg,#E7F6EE);
  color:var(--status-ok-fg,#15803D);
}
.da-wrap .statchip{
  border-radius:6px;font-size:12px;padding:4px 10px;
  background:var(--status-action-bg);border-color:var(--status-action-border);
  color:var(--status-action-fg);
}
.da-wrap .statchip .dot{background:var(--status-action-fg)!important}
.da-wrap .statchip b{color:var(--status-action-fg)}

/* OFR toggle — on = need-action red */
.vh-tgl{
  width:40px;height:22px;border-radius:11px;
  border:1px solid var(--border,#e2e8f0);background:var(--status-neutral-bg,#F1F5F9);
  position:relative;cursor:pointer;padding:0;vertical-align:middle;
  transition:background .15s,border-color .15s;
}
.vh-tgl .kn{
  position:absolute;top:2px;left:2px;width:16px;height:16px;border-radius:50%;
  background:#fff;box-shadow:0 1px 2px rgba(0,0,0,.2);transition:left .15s;
}
.vh-tgl.on{background:var(--status-action-fg);border-color:var(--status-action-fg)}
.vh-tgl.on .kn{left:20px}
.vh-tgl:disabled{opacity:.5;cursor:wait}
.vh-chip{cursor:pointer;user-select:none}
.vh-chip:hover{border-color:var(--text,#16202e)}

/* Summary cards — flat, status accent rail */
.vh-cards{display:grid;grid-template-columns:1fr 1fr 1fr;gap:10px;margin:0 0 12px}
.vh-card{
  background:var(--surface,#fff);border:1px solid var(--border,#e2e8f0);
  border-radius:8px;padding:12px 14px 10px;min-width:0;
  border-left:3px solid var(--border-strong,#cbd5e1);
  box-shadow:none;
}
.vh-cards .vh-card:nth-child(1){border-left-color:var(--status-ok-fg)}
.vh-cards .vh-card:nth-child(2){border-left-color:var(--status-action-fg)}
.vh-cards .vh-card:nth-child(3){border-left-color:var(--status-warn-fg)}
.vh-cards .vh-card:nth-child(1) h4 .dot{background:var(--status-ok-fg)!important}
.vh-cards .vh-card:nth-child(2) h4 .dot{background:var(--status-action-fg)!important}
.vh-cards .vh-card:nth-child(3) h4 .dot{background:var(--status-warn-fg)!important}
.vh-card h4{
  margin:0 0 8px;font-size:12px;font-weight:800;letter-spacing:.04em;
  text-transform:uppercase;color:var(--text-muted,#475569);
  display:flex;align-items:center;gap:6px;
}
.vh-card h4 .n{
  margin-left:auto;font-family:var(--font-mono,ui-monospace,monospace);
  font-size:20px;font-weight:800;color:var(--text,#16202e);letter-spacing:-.02em;
}
.vh-card .dot{width:8px;height:8px;border-radius:50%;display:inline-block;margin-right:2px;vertical-align:baseline}
.vh-cols{display:grid;grid-template-columns:repeat(auto-fit,minmax(140px,1fr));gap:0 12px;align-items:start}
.vh-sub{
  font-size:10px;font-weight:700;letter-spacing:.08em;text-transform:uppercase;
  color:var(--text-light,#64748b);margin:0 0 4px;
}
.vh-line{
  display:inline-flex;align-items:center;gap:4px;font-size:12.5px;line-height:1.5;
  cursor:pointer;border-radius:4px;padding:2px 5px;margin:0 0 1px;max-width:100%;
  color:var(--text,#16202e);
}
.vh-line:hover{background:var(--bg,#f1f5f9)}
.vh-line b{font-family:var(--font-mono,ui-monospace,monospace);font-weight:700;white-space:nowrap;color:var(--text-muted,#475569)}
.vh-line span{overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
@media (max-width:900px){.vh-cards{grid-template-columns:1fr}}

/* Toolbar — one quiet filter bar */
.da-wrap .da-toolbar{
  border-radius:8px;padding:8px 10px;margin-bottom:8px;
  border-color:var(--border,#e2e8f0);box-shadow:none;
  background:var(--surface,#fff);
}
.da-wrap .da-flt{
  font-size:13px;padding:7px 10px;border-radius:6px;
  border-color:var(--border-strong,#cbd5e1);max-width:200px;
}
.da-wrap .daterange-fld{border-radius:6px;border-color:var(--border-strong,#cbd5e1)}
.da-wrap .btn2{border-radius:6px}
.da-wrap .btn2.primary{
  background:var(--theme-accent,#2563eb);border-color:var(--theme-accent,#2563eb);
}
.da-wrap .da-chips{margin-top:6px}

/* Table — readable, keep horizontal scroll mechanics */
.da-wrap .tablewrap{
  overflow:hidden !important;border-radius:8px;margin-top:8px;
  border-color:var(--border,#e2e8f0);box-shadow:none;
}
.da-wrap .vh-tbl-x{
  overflow-x:auto !important;overflow-y:visible !important;
  scrollbar-width:thin !important;scrollbar-color:var(--border-strong,#cbd5e1) var(--bg,#f1f5f9);
  -ms-overflow-style:auto !important;
}
.da-wrap .vh-tbl-x::-webkit-scrollbar{display:block !important;width:10px;height:10px}
.da-wrap .vh-tbl-x::-webkit-scrollbar-track{background:var(--bg,#f1f5f9);border-radius:0}
.da-wrap .vh-tbl-x::-webkit-scrollbar-thumb{background:var(--border-strong,#cbd5e1);border-radius:5px}
.da-wrap .vh-tbl-x::-webkit-scrollbar-thumb:hover{background:var(--text-light,#64748b)}
.da-wrap .vh-tbl-x > table{width:max-content;min-width:100%;border-collapse:collapse}
.da-wrap .tablewrap thead th{
  font-size:11px !important;font-weight:700;letter-spacing:.03em;text-transform:uppercase;
  padding:8px 10px !important;white-space:normal !important;line-height:1.25;
  max-width:7.5em;vertical-align:bottom;
  color:var(--text-muted,#475569)!important;background:var(--bg,#f1f5f9)!important;
  border-bottom:1px solid var(--border,#e2e8f0)!important;
}
.da-wrap .tablewrap thead th.srt{cursor:pointer;user-select:none}
.da-wrap .tablewrap thead th.srt:hover{background:#EEF3FB!important;color:var(--theme-accent-dark,#1d4ed8)!important}
.da-wrap .tablewrap thead th .ar{color:var(--theme-accent,#2563eb);font-size:10px;margin-left:2px}
.da-wrap .tablewrap tbody td{
  font-size:13.5px !important;padding:9px 12px !important;white-space:nowrap;
  color:var(--text,#16202e);border-bottom-color:var(--da-line-soft,#EEF1F6);
}
.da-wrap .tablewrap tbody tr:hover{filter:brightness(.98)}
.da-wrap .tablewrap .meta{font-size:12.5px !important;color:var(--text-muted,#475569)!important}
.da-wrap .tablewrap .nm{font-size:13.5px !important;font-weight:700}
.da-wrap .tablewrap .nm.vh-op-green a{color:var(--status-ok-fg,#15803D)}
.da-wrap .tablewrap .nm.vh-op-red a{color:var(--status-action-fg,#B91C1C)}
.da-wrap .tablewrap .nm.vh-op-amber a{color:var(--status-warn-fg,#B45309)}
.da-wrap .tablewrap .nm.vh-op-slate a,.da-wrap .tablewrap .nm.vh-op-blue a{color:var(--status-neutral-fg,#475569)}
.da-wrap .tablewrap .vh-numcell{display:inline-flex;align-items:center;gap:6px;max-width:100%}
.da-wrap .tablewrap .vh-qr{
  border:0;background:transparent;color:var(--text-light,#64748b);cursor:pointer;
  padding:2px 4px;border-radius:4px;line-height:1;font-size:13px;
}
.da-wrap .tablewrap .vh-qr:hover{color:var(--theme-accent,#2563eb);background:var(--bg,#f1f5f9)}
.da-wrap .tablewrap .vh-ro{
  border:0;background:transparent;color:var(--text-light,#64748b);cursor:pointer;
  padding:2px 4px;border-radius:4px;line-height:1;font-size:11px;font-weight:800;
  letter-spacing:.04em;font-family:var(--font);
}
.da-wrap .tablewrap .vh-ro.has{color:var(--status-ok-fg,#15803D)}
.da-wrap .tablewrap .vh-ro.off{color:var(--status-action-fg,#B91C1C)}
.da-wrap .tablewrap .vh-ro:hover{background:var(--bg,#f1f5f9)}
.da-wrap .tablewrap .vh-oilcell{display:inline-flex;align-items:center;gap:5px;white-space:nowrap}
.da-wrap .tablewrap .vh-oil{
  border:0;background:transparent;color:var(--text-light,#64748b);cursor:pointer;
  padding:2px 4px;border-radius:4px;line-height:1;font-size:11px;font-weight:800;
  letter-spacing:.04em;font-family:var(--font);
}
.da-wrap .tablewrap .vh-oil.has{color:var(--status-ok-fg,#15803D)}
.da-wrap .tablewrap .vh-oil.off{color:var(--status-action-fg,#B91C1C)}
.da-wrap .tablewrap .vh-oil:hover{background:var(--bg,#f1f5f9)}
.da-wrap .tablewrap .vh-regcell{display:inline-flex;align-items:center;gap:5px;white-space:nowrap}
.da-wrap .tablewrap .vh-regdt{min-width:4.5em}
.da-wrap .tablewrap .vh-regup,
.da-wrap .tablewrap .vh-regview,
.da-wrap .tablewrap .vh-roup,
.da-wrap .tablewrap .vh-oilup{
  border:0;background:transparent;color:var(--text-light,#64748b);cursor:pointer;
  padding:2px 4px;border-radius:4px;line-height:1;font-size:13px;text-decoration:none;
  display:inline-flex;align-items:center;justify-content:center;
}
.da-wrap .tablewrap .vh-regup:hover,
.da-wrap .tablewrap .vh-regview:hover,
.da-wrap .tablewrap .vh-roup:hover,
.da-wrap .tablewrap .vh-oilup:hover{filter:brightness(.9);background:var(--bg,#f1f5f9)}
.da-wrap .tablewrap .vh-regview.has{color:var(--status-ok-fg,#15803D)}
.da-wrap .tablewrap .vh-regview.off{color:var(--status-action-fg,#B91C1C)}
.da-wrap .tablewrap .vh-regup.has{color:var(--status-ok-fg,#15803D)}
.da-wrap .tablewrap .vh-regdt.warn{color:var(--status-action-fg,#B91C1C);font-weight:700}
.da-wrap #ciRows tr.vh-reg-warn td{background:color-mix(in srgb, var(--status-action-bg,#FEE2E2) 55%, transparent)}
.da-wrap #ciRows tr.vh-reg-warn:hover td{filter:brightness(.98)}
#vhRegFile,#vhInsFile,#vhDocFile{
  position:fixed !important;left:0;bottom:0;width:100% !important;height:44px !important;
  opacity:.01 !important;overflow:hidden;z-index:0;pointer-events:none;margin:0;clip:auto;
}
@media (max-width:760px){
  .vh-drawer,.vh-drawer.vh-mid,.vh-drawer.vh-wide{width:100vw}
  .vh-drbtns{margin-left:auto;margin-top:0;padding-bottom:0}
}
.vh-qr-modal{
  display:none;position:fixed;inset:0;z-index:450;align-items:center;justify-content:center;
  background:rgba(15,23,42,.45);padding:16px;
}
.vh-qr-modal.on{display:flex}
.vh-doc-card{
  width:min(960px,96vw);height:min(90dvh,900px);max-height:90dvh;
  display:flex;flex-direction:column;text-align:left;min-width:0;padding:12px;
}
.vh-doc-card h4{margin:0 40px 6px 0}
.vh-doc-open{
  display:inline-flex;align-self:flex-start;margin:0 40px 8px 0;
  font-size:13px;font-weight:700;color:var(--theme-accent,#2563eb);text-decoration:none;
}
.vh-doc-body{flex:1;min-height:0;background:#111;border-radius:8px;overflow:hidden}
.vh-doc-body iframe,.vh-doc-body img{width:100%;height:100%;border:0;object-fit:contain;background:#111}
.vh-qr-card{
  position:relative;background:var(--surface,#fff);border:1px solid var(--border,#e2e8f0);border-radius:10px;
  padding:18px 20px 16px;min-width:min(280px,92vw);text-align:center;box-shadow:0 12px 36px rgba(15,23,42,.2);
}
.vh-qr-card .vh-qr-x{
  position:absolute;top:8px;right:10px;border:0;background:transparent;cursor:pointer;
  color:var(--text-light,#64748b);font-size:16px;line-height:1;padding:4px 6px;border-radius:4px;
}
.vh-qr-card .vh-qr-x:hover{color:var(--text,#16202e);background:var(--bg,#f1f5f9)}
.vh-qr-card h4{margin:0 28px 4px 0;font-size:15px;font-weight:800;color:var(--text,#16202e)}
.vh-qr-card .vh-qr-sub{font-size:12px;color:var(--text-light,#64748b);margin-bottom:12px;word-break:break-all;font-family:var(--font-mono,ui-monospace,monospace)}
.vh-qr-card #vhQrBox{display:inline-flex;justify-content:center;margin:0 auto}
.vh-qr-card #vhQrBox img,.vh-qr-card #vhQrBox canvas{display:block}
.vh-qr-pick{
  width:min(520px,96vw);max-height:min(82vh,720px);text-align:left;display:flex;flex-direction:column;
  padding:16px 16px 12px;min-width:0;
}
.vh-qr-pick .vh-qr-sub{margin-bottom:8px}
.vh-qr-pick-tools{display:flex;flex-wrap:wrap;gap:6px;align-items:center;margin-bottom:8px}
.vh-qr-pick-tools input[type=search]{
  flex:1;min-width:140px;border:1px solid var(--border,#e2e8f0);border-radius:7px;
  padding:6px 10px;font-size:13px;background:#fff;
}
.vh-qr-pick-tools .btn2{font-size:12px;padding:5px 9px}
.vh-qr-pick-list{
  flex:1;min-height:180px;max-height:46vh;overflow:auto;border:1px solid var(--border,#e2e8f0);
  border-radius:8px;background:#fff;
}
.vh-qr-pick-row{
  display:flex;align-items:flex-start;gap:8px;padding:8px 10px;border-bottom:1px solid #F1F5F9;
  cursor:pointer;font-size:13px;
}
.vh-qr-pick-row:last-child{border-bottom:0}
.vh-qr-pick-row:hover{background:#F8FAFC}
.vh-qr-pick-row input{margin-top:2px;flex-shrink:0}
.vh-qr-pick-row .nm{font-weight:700;color:var(--text,#16202e)}
.vh-qr-pick-row .meta{font-size:11.5px;color:var(--text-light,#64748b);word-break:break-all}
.vh-qr-pick-foot{
  display:flex;align-items:center;gap:8px;flex-wrap:wrap;margin-top:10px;padding-top:4px;
}
.vh-qr-pick-foot .cnt{font-size:12.5px;color:var(--text-light,#64748b);margin-right:auto}
.vh-qr-pick-empty{padding:28px 12px;text-align:center;color:#94A3B8;font-size:13px}

.da-wrap .tablewrap .pill{font-size:12px !important;padding:3px 9px;border-radius:6px}
.da-wrap .tablewrap .vh-act{
  display:flex;flex-direction:column;align-items:stretch;gap:4px;white-space:normal;
}
.da-wrap .tablewrap .vh-act .btn2{font-size:12px;padding:4px 9px;border-radius:6px;width:100%;justify-content:center}
.da-wrap .tablefoot{border-top-color:var(--border,#e2e8f0);font-size:12.5px}

/* Drawers */
.vh-hx{padding:2px 7px;font-size:10.5px;margin-left:5px;vertical-align:middle}
.vh-scrim{display:none;position:fixed;inset:0;background:rgba(15,23,42,.4);z-index:390}
.vh-scrim.on{display:block}
.vh-drawer{
  position:fixed;top:0;right:0;width:min(440px,100vw);height:100vh;box-sizing:border-box;
  background:var(--surface,#fff);border-left:1px solid var(--border,#e2e8f0);
  box-shadow:-8px 0 28px rgba(15,23,42,.12);z-index:400;padding:16px 18px;overflow:hidden;
  transform:translateX(calc(100% + 40px));visibility:hidden;
  transition:transform .22s ease,visibility .22s;display:flex;flex-direction:column;
}
.vh-drawer.on{transform:translateX(0);visibility:visible}
.vh-drawer .vh-scrollarea{flex:1;min-height:0;overflow-y:auto;scrollbar-width:thin}
.vh-drawer h3{margin:0 0 14px;font-size:16px;font-weight:800;display:flex;align-items:center;gap:8px;flex-wrap:wrap;color:var(--text,#16202e)}
.vh-drawer h3 span{color:var(--text-light,#64748b);font-weight:500;font-size:13px}
.vh-x{border:0;background:transparent;font-size:15px;cursor:pointer;color:var(--text-light,#64748b);min-width:36px;min-height:36px}
.vh-fgrid{display:grid;grid-template-columns:1fr 1fr;gap:9px 12px}
.vh-drawer label{
  display:flex;flex-direction:column;gap:3px;font-size:10.5px;letter-spacing:.06em;
  text-transform:uppercase;color:var(--text-light,#64748b);margin-top:4px;
}
/* stacked actions come from .da-wrap .tablewrap .vh-act above */
.vh-wide{width:min(720px,100vw)}
.vh-mid{width:min(560px,100vw)}
.vh-cur{font-size:11px;font-family:var(--font-mono,ui-monospace,monospace);color:var(--text-light,#64748b);text-transform:none;letter-spacing:0}
.vh-rec{border:1px solid var(--border,#e2e8f0);border-radius:6px;padding:8px 10px;margin-bottom:7px;background:var(--bg,#f1f5f9)}
.vh-rec .hd{display:flex;align-items:center;gap:7px;font-size:12.5px}
.vh-rec .hd .ic{font-size:15px}
.vh-rec .hd b{flex:1;min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.vh-rec .meta{font-size:11px;color:var(--text-muted,#475569);margin-top:3px;line-height:1.5}
.vh-rec .meta b{color:inherit;font-weight:600}
.vh-openpill{font-size:9.5px;letter-spacing:.07em;padding:2px 7px;border-radius:4px;text-transform:uppercase;white-space:nowrap}
.vh-openpill.open{background:var(--status-warn-bg);color:var(--status-warn-fg)}
.vh-openpill.done{background:var(--status-ok-bg);color:var(--status-ok-fg)}
.vh-step{
  font-size:10.5px;letter-spacing:.09em;text-transform:uppercase;font-weight:700;
  color:var(--text-light,#64748b);margin:10px 0 6px;
  border-bottom:1px solid var(--border,#e2e8f0);padding-bottom:4px;
}
.vh-mtypes{display:grid;grid-template-columns:repeat(auto-fill,minmax(105px,1fr));gap:7px}
.vh-mtype{
  border:1px solid var(--border,#e2e8f0);border-radius:6px;padding:9px 6px;text-align:center;
  cursor:pointer;background:var(--bg,#f1f5f9);
}
.vh-mtype:hover{border-color:var(--text-muted,#475569)}
.vh-mtype.on{border:2px solid var(--theme-accent,#2563eb);padding:8px 5px;background:#fff}
.vh-mtype .ic{font-size:20px;display:block;margin-bottom:3px}
.vh-mtype b{display:block;font-size:11px;line-height:1.25}
.vh-mtype small{color:var(--text-light,#64748b);font-size:9.5px;text-transform:uppercase;letter-spacing:.06em}
.vh-fgrid3{grid-template-columns:1fr 1fr 1fr}
.vh-drawer input,.vh-drawer select,.vh-drawer textarea{
  border:1px solid var(--border-strong,#cbd5e1);border-radius:6px;padding:7px 9px;
  font-size:13.5px;font-family:inherit;background:#fff;color:inherit;width:100%;min-width:0;box-sizing:border-box;
}
.vh-fgrid label,.vh-fgrid3 label{min-width:0}
.vh-req{display:none}
.vh-drawer label:has(.vh-req), .vh-lbl:has(.vh-req){color:var(--status-action-fg);font-weight:700}
label .vh-req{display:inline;margin-left:1px}
.vh-lbl{display:flex;gap:2px}
.vh-drawer input:focus,.vh-drawer select:focus,.vh-drawer textarea:focus{
  outline:2px solid var(--theme-accent,#2563eb);outline-offset:-1px;
}
.vh-drbtns{display:flex;gap:8px;align-items:center;margin-left:auto;flex-shrink:0}
.vh-drbtns .btn2{min-height:40px}
.vh-full{margin-left:auto;font-size:12px;color:var(--text-light,#64748b)}
.vh-hxbody .it{border-bottom:1px solid var(--border,#e2e8f0);padding:8px 2px}
.vh-hxbody .it .top{display:flex;justify-content:space-between;font-size:11px;color:var(--text-light,#64748b);font-family:var(--font-mono,ui-monospace,monospace)}
.vh-hxbody .it .msg{font-size:13px;margin-top:2px}

/* Excel-style bulk grid */
.vh-grid-panel{
  display:none;position:fixed;inset:12px;z-index:420;background:var(--surface,#fff);
  border:1px solid var(--border,#e2e8f0);border-radius:8px;box-shadow:0 16px 48px rgba(15,23,42,.22);
  flex-direction:column;overflow:hidden;
}
.vh-grid-panel.on{display:flex}
.vh-grid-hd{
  display:flex;align-items:center;gap:10px;flex-wrap:wrap;padding:12px 16px;
  border-bottom:1px solid var(--border,#e2e8f0);background:var(--bg,#f1f5f9);
}
.vh-grid-hd h3{margin:0;font-size:15px;font-weight:800;color:var(--text,#16202e)}
.vh-grid-hd .vh-grid-meta{font-size:12.5px;color:var(--text-light,#64748b)}
.vh-grid-hd .vh-grid-acts{margin-left:auto;display:flex;gap:7px;align-items:center;flex-wrap:wrap}
.vh-grid-body{flex:1;min-height:0;overflow:auto;padding:0}
.vh-grid-tbl{width:100%;border-collapse:separate;border-spacing:0;min-width:980px}
.vh-grid-tbl thead th{
  position:sticky;top:0;z-index:2;background:var(--bg,#f1f5f9);color:var(--text-muted,#475569);
  font-size:11px;font-weight:700;letter-spacing:.03em;text-transform:uppercase;
  text-align:left;padding:10px 8px;border-bottom:1px solid var(--border,#e2e8f0);
  white-space:normal;line-height:1.25;max-width:9em;vertical-align:bottom;
}
.vh-grid-tbl thead th.vh-sticky,.vh-grid-tbl tbody td.vh-sticky{
  position:sticky;left:0;z-index:1;background:var(--surface,#fff);
  box-shadow:2px 0 0 var(--border,#e2e8f0);
}
.vh-grid-tbl thead th.vh-sticky{z-index:3;background:var(--bg,#f1f5f9)}
.vh-grid-tbl tbody td{
  padding:4px 6px;border-bottom:1px solid var(--da-line-soft,#EEF1F6);vertical-align:middle;
}
.vh-grid-tbl tbody tr.dirty td{background:var(--status-info-bg,#eff6ff)}
.vh-grid-tbl tbody tr.dirty td.vh-sticky{background:var(--status-info-bg,#eff6ff)}
.vh-grid-tbl .vh-gnum{font-weight:700;font-size:13px;padding-left:12px;white-space:nowrap}
.vh-grid-tbl input,.vh-grid-tbl select{
  width:100%;box-sizing:border-box;border:1px solid transparent;border-radius:4px;
  background:transparent;padding:6px 8px;font-size:13px;color:var(--text,#16202e);
  font-family:var(--font-mono,ui-monospace,monospace);
}
.vh-grid-tbl select{font-family:inherit}
.vh-grid-tbl input:hover,.vh-grid-tbl select:hover{border-color:var(--border,#e2e8f0);background:var(--surface,#fff)}
.vh-grid-tbl input:focus,.vh-grid-tbl select:focus{
  outline:none;border-color:var(--theme-accent,#2563eb);background:var(--surface,#fff);
  box-shadow:0 0 0 2px color-mix(in srgb, var(--theme-accent,#2563eb) 22%, transparent);
}
.vh-grid-tbl input[type=number]{-moz-appearance:textfield}
.vh-grid-tbl input[type=number]::-webkit-outer-spin-button,
.vh-grid-tbl input[type=number]::-webkit-inner-spin-button{-webkit-appearance:none;margin:0}
.vh-scrim.vh-grid-scrim{z-index:410}
</style>

<div class="da-wrap">

  <div class="da-headrow">
    <div class="vh-title-row">
      <h2>Vehicles</h2>
      <button type="button" class="btn2 vh-insbtn<%=hasIns?" has":""%>" id="vhInsBtn"
              data-href="<%=insHref%>"
              onclick="vhInsClick(event)"
              title="<%=hasIns?("Auto Insurance "+insYear+" on file — click to view, Shift-click to replace"):("Upload Auto Insurance "+insYear)%>">
        <i class="fas fa-file-upload" aria-hidden="true"></i> Auto Insurance
      </button>
    </div>
    <div style="display:flex;gap:7px;align-items:center;flex-wrap:wrap">
      <span class="statchip vh-chip" onclick="vhChip('filterRep','1')"><span class="dot" style="background:var(--da-red)"></span><b><%=cntRepair%></b> out for repair</span>
      <button type="button" class="btn2 sm" id="vhSumBtn" onclick="vhSummary()">Hide summary</button>
      <button type="button" class="btn2" onclick="vhGridOpen()" title="Edit filtered vehicles in a spreadsheet"><i class="fas fa-table"></i> Grid Edit</button>
      <button type="button" class="btn2" onclick="vhPrintQrOpen()" title="Print VIN QR codes for Operational and Grounded vehicles"><i class="fas fa-qrcode"></i> Print QR</button>
      <button type="button" class="btn2" onclick="vhExcelExport()" title="Download filtered vehicles to Excel"><i class="fas fa-file-excel"></i> Excel</button>
      <button type="button" class="btn2" onclick="mvpxPrint('')" title="Download PDF"><i class="fas fa-file-pdf"></i> PDF</button>
      <button type="button" class="btn2 primary" onclick="submitPageDataForm('<%=SubmitType.CREATE%>','<%=_searchBean.getController()%>');">&#xFF0B; New</button>
    </div>
  </div>

  <%int cntGrounded = 0;
    for(Map.Entry<String,Integer> e : opCnt.entrySet())
        if (e.getKey().toLowerCase().contains("grounded")) cntGrounded += e.getValue();
    String defOpVal = "";
    for (String v : opNames) {
      if (v.toLowerCase().startsWith("oper")) { defOpVal = v.toLowerCase(); break; }
    }
    if (defOpVal.length() == 0) defOpVal = "operational";
  %>
  <div class="vh-cards">
    <div class="vh-card">
      <h4 onclick="vhChip('filterOp','<%=defOpVal%>')" style="cursor:pointer"><span class="dot" style="background:var(--da-green)"></span> Operational <span class="n"><%=cntOper%></span></h4>
      <div class="vh-cols">
        <div>
          <div class="vh-sub">By Service Type</div>
          <%for(Map.Entry<String,Integer> e : tierOpCnt.entrySet()){%>
          <div class="vh-line" onclick="vhChip2('<%=defOpVal%>','filterTier','<%=e.getKey().toLowerCase()%>')"><span><%=e.getKey().replace('_',' ')%></span><b>(<%=e.getValue()%>)</b></div>
          <%}%>
        </div>
        <div>
          <div class="vh-sub">By Provider</div>
          <%for(Map.Entry<String,Integer> e : provOpCnt.entrySet()){%>
          <div class="vh-line" onclick="vhChip2('<%=defOpVal%>','filterProv','<%=e.getKey().toLowerCase()%>')"><span><%=e.getKey()%></span><b>(<%=e.getValue()%>)</b></div>
          <%}%>
        </div>
      </div>
    </div>

    <div class="vh-card">
      <h4 onclick="vhChip('filterOp','grounded')" style="cursor:pointer"><span class="dot" style="background:var(--da-red)"></span> Grounded <span class="n"><%=cntGrounded%></span></h4>
      <div class="vh-cols">
        <div>
          <div class="vh-sub">By Service Type</div>
          <%for(Map.Entry<String,Integer> e : tierGrCnt.entrySet()){%>
          <div class="vh-line" onclick="vhChip2('grounded','filterTier','<%=e.getKey().toLowerCase()%>')"><span><%=e.getKey().replace('_',' ')%></span><b>(<%=e.getValue()%>)</b></div>
          <%}%>
        </div>
        <div>
          <div class="vh-sub">By Provider</div>
          <%for(Map.Entry<String,Integer> e : provGrCnt.entrySet()){%>
          <div class="vh-line" onclick="vhChip2('grounded','filterProv','<%=e.getKey().toLowerCase()%>')"><span><%=e.getKey()%></span><b>(<%=e.getValue()%>)</b></div>
          <%}%>
        </div>
      </div>
    </div>

    <div class="vh-card">
      <h4 onclick="vhChip('filterRep','1')" style="cursor:pointer"><span class="dot" style="background:var(--da-red)"></span> Out for Repair <span class="n"><%=cntRepair%></span></h4>
      <%if(cntRepair == 0){%>
      <div class="vh-sub">No vehicles flagged</div>
      <%} else {%>
      <div class="vh-cols">
        <div>
          <div class="vh-sub">By Service Type</div>
          <%for(Map.Entry<String,Integer> e : tierRpCnt.entrySet()){%>
          <div class="vh-line" onclick="vhChip2r('filterTier','<%=e.getKey().toLowerCase()%>')"><span><%=e.getKey().replace('_',' ')%></span><b>(<%=e.getValue()%>)</b></div>
          <%}%>
        </div>
        <div>
          <div class="vh-sub">By Provider</div>
          <%for(Map.Entry<String,Integer> e : provRpCnt.entrySet()){%>
          <div class="vh-line" onclick="vhChip2r('filterProv','<%=e.getKey().toLowerCase()%>')"><span><%=e.getKey()%></span><b>(<%=e.getValue()%>)</b></div>
          <%}%>
        </div>
      </div>
      <%}%>
    </div>
  </div>

  <div class="da-toolbar">
    <div class="daterange-fld" title="Rental start range">
      <span style="color:var(--da-faint)">&#128197;</span>
      <input type="date" id="filterFrom" onchange="mvpxDateSearch()">
      <span class="dash">&ndash;</span>
      <input type="date" id="filterTo" onchange="mvpxDateSearch()">
    </div>
    <select class="da-flt" id="filterNum" onchange="mvpxApplyFilters()" style="max-width:160px">
      <option value="">All vehicles</option>
      <%
        List<String> vehNums = new ArrayList<String>();
        for (String[] vr : rows) {
          if (vr[1] == null || vr[1].length() == 0) continue;
          String opLc = vr[14] == null ? "" : vr[14].toLowerCase();
          if (!opLc.startsWith("oper") && opLc.indexOf("grounded") < 0) continue;
          if (!vehNums.contains(vr[1])) vehNums.add(vr[1]);
        }
        Collections.sort(vehNums);
        for (String vn : vehNums) {
      %>
      <option value="<%=vn.toLowerCase()%>"><%=vn%></option>
      <%}%>
    </select>
    <select class="da-flt" id="filterTier" onchange="mvpxApplyFilters()">
      <option value="">All service tiers</option>
      <%for(String v : tierNames){%><option value="<%=v.toLowerCase()%>"><%=v%></option><%}%>
    </select>
    <select class="da-flt" id="filterProv" onchange="mvpxApplyFilters()">
      <option value="">All providers</option>
      <%for(String v : provNames){%><option value="<%=v.toLowerCase()%>"><%=v%></option><%}%>
    </select>
    <select class="da-flt" id="filterOp" onchange="mvpxApplyFilters()">
      <option value="<%=defOpVal%>" selected>Operational</option>
      <option value="grounded">Grounded</option>
    </select>
    <select class="da-flt" id="filterSt" onchange="mvpxApplyFilters()">
      <option value="">All status</option>
      <option value="active" selected>Active</option>
      <option value="inactive">Inactive</option>
    </select>
    <select class="da-flt" id="filterRep" onchange="mvpxApplyFilters()">
      <option value="" selected>Repair: all</option>
      <option value="1">Out for repair</option>
      <option value="0">In service</option>
    </select>
  </div>

  <div class="da-chips" id="activeChips"></div>

  <%if(_errorBean != null && _errorBean.getType().length() > 0){%>
  <div class="row text-center mt-2">
    <section class="alert_section">
      <div class="alert-box <%=_errorBean.getType()%>Color"><%=_errorBean.getMesg()%></div>
    </section>
  </div>
  <%}%>

  <div class="tablewrap">
    <div class="vh-tbl-x">
    <table>
      <thead>
        <tr>
          <th class="srt" onclick="mvpxSort(this)">Vehicle Number<span class="ar"></span></th>
          <th class="srt" onclick="mvpxSort(this)">VIN Number<span class="ar"></span></th>
          <th class="srt" onclick="mvpxSort(this)">Registration Expiry<span class="ar"></span></th>
          <th class="srt" onclick="mvpxSort(this)">Odometer<span class="ar"></span></th>
          <th class="srt" onclick="mvpxSort(this)">Last Odometer Reported Date<span class="ar"></span></th>
          <th class="srt" onclick="mvpxSort(this)">Tire Tread<span class="ar"></span></th>
          <th class="srt" onclick="mvpxSort(this)">Last Oil Change Mileage<span class="ar"></span></th>
          <th class="srt" onclick="mvpxSort(this)">Last Oil Change Date<span class="ar"></span></th>
          <th class="srt" onclick="mvpxSort(this)">Service Tier<span class="ar"></span></th>
          <th class="srt" onclick="mvpxSort(this)">Rental Start<span class="ar"></span></th>
          <th class="srt" onclick="mvpxSort(this)">Rental End<span class="ar"></span></th>
          <th class="srt" onclick="mvpxSort(this)">Op Status<span class="ar"></span></th>
          <th class="srt" onclick="mvpxSort(this)">Out for Repair<span class="ar"></span></th>
          <th>Actions</th>
        </tr>
      </thead>
      <tbody id="ciRows">
        <%if(rows.isEmpty()){%>
        <tr><td colspan="14" class="da-empty">No vehicles found.</td></tr>
        <%}%>
        <%for(String[] r : rows){
            String opPill = "slate";
            String opLc = r[14].toLowerCase();
            if (opLc.startsWith("oper")) { opPill = "green"; }
            else if (opLc.contains("grounded")) { opPill = "red"; }
            else if (opLc.contains("repair")) { opPill = "amber"; }
            else if (opLc.length() > 0) { opPill = "slate"; }
            String vinAttr = r[2].replace("&","&amp;").replace("\"","&quot;").replace("<","&lt;");
            boolean hasReg = r.length > 19 && r[19].length() > 0;
            String regHref = hasReg ? ("../" + r[19].replace("\\","/")) : "";
            boolean hasRo = r.length > 20 && r[20].length() > 0;
            String roHref = hasRo ? ("../" + r[20].replace("\\","/")) : "";
            boolean hasOil = r.length > 21 && r[21].length() > 0;
            String oilHref = hasOil ? ("../" + r[21].replace("\\","/")) : "";
            boolean regWarn = false;
            if (r[3].length() > 0) {
              try {
                String[] _dp = r[3].split("/");
                if (_dp.length == 3) {
                  Calendar _exp = Calendar.getInstance();
                  _exp.clear();
                  _exp.set(Integer.parseInt(_dp[2]), Integer.parseInt(_dp[0]) - 1, Integer.parseInt(_dp[1]));
                  Calendar _lim = Calendar.getInstance();
                  _lim.set(Calendar.HOUR_OF_DAY, 0);
                  _lim.set(Calendar.MINUTE, 0);
                  _lim.set(Calendar.SECOND, 0);
                  _lim.set(Calendar.MILLISECOND, 0);
                  _lim.add(Calendar.DATE, regWarnDays);
                  regWarn = !_exp.after(_lim);
                }
              } catch (Exception _dx) { regWarn = false; }
            }
        %>
        <tr class="<%=regWarn?"vh-reg-warn":""%>" data-id="<%=r[0]%>"
            data-num="<%=r[1].toLowerCase()%>"
            data-tier="<%=r[9].toLowerCase()%>"
            data-prov="<%=r[13].toLowerCase()%>"
            data-op="<%=r[14].toLowerCase()%>"
            data-st="<%=r[17].toLowerCase()%>"
            data-rep="<%=r[18]%>"
            data-days="<%=r[12]%>"
            data-vin="<%=vinAttr%>"
            data-regpdf="<%=hasReg ? r[19].replace("&","&amp;").replace("\"","&quot;") : ""%>"
            data-ropdf="<%=hasRo ? r[20].replace("&","&amp;").replace("\"","&quot;") : ""%>"
            data-oilpdf="<%=hasOil ? r[21].replace("&","&amp;").replace("\"","&quot;") : ""%>">
          <td class="nm vh-op-<%=opPill%>"><span class="vh-numcell">
            <a href="javascript:void(0)" style="color:inherit" onclick="vhEdit('<%=r[0]%>')" title="Edit on this page"><%=r[1]%></a>
            <%if(r[2].length()>0){%>
            <button type="button" class="vh-qr" onclick="vhVinQr(this)" data-vin="<%=vinAttr%>" data-num="<%=r[1].replace("&","&amp;").replace("\"","&quot;")%>" title="Show VIN QR code"><i class="fas fa-qrcode" aria-hidden="true"></i></button>
            <%}%>
            <button type="button" class="vh-ro<%=hasRo?" has":" off"%>" data-href="<%=roHref%>" onclick="vhRoView(this)" title="<%=hasRo?"View RO document":"Upload RO document"%>">RO</button>
            <button type="button" class="vh-roup" onclick="vhRoUpload('<%=r[0]%>','<%=r[1].replace("'","\\'")%>', this)" title="Upload RO document"><i class="fas fa-file-upload" aria-hidden="true"></i></button>
          </span></td>
          <td class="meta"><%=r[2].length()>0?r[2]:"&mdash;"%></td>
          <td class="meta" data-sort="<%=r[3]%>"><span class="vh-regcell">
            <span class="vh-regdt<%=regWarn?" warn":""%>" title="<%=regWarn?("Registration expires within "+regWarnDays+" days (or already expired)"):"Registration expiry"%>"><%=r[3].length()>0?r[3]:"&mdash;"%></span>
            <button type="button" class="vh-regview<%=hasReg?" has":" off"%>" data-href="<%=regHref%>" onclick="vhRegView(this)" title="<%=hasReg?"View registration form":"No registration form uploaded yet"%>"><i class="fas fa-eye" aria-hidden="true"></i></button>
            <button type="button" class="vh-regup<%=hasReg?" has":""%>" onclick="vhRegUpload('<%=r[0]%>','<%=r[1].replace("'","\\'")%>', this)" title="Upload registration form (RegistrationForms)"><i class="fas fa-file-upload" aria-hidden="true"></i></button>
          </span></td>
          <td class="meta"><%=r[4].length()>0?r[4]:"&mdash;"%></td>
          <td class="meta"><%=r[5].length()>0?r[5]:"&mdash;"%></td>
          <td class="meta"><%=r[6].length()>0?r[6]:"&mdash;"%></td>
          <td class="meta"><span class="vh-oilcell">
            <span><%=r[7].length()>0?r[7]:"&mdash;"%></span>
            <button type="button" class="vh-oil<%=hasOil?" has":" off"%>" data-href="<%=oilHref%>" onclick="vhOilView(this)" title="<%=hasOil?"View oil change document":"Upload oil change document"%>">Oil</button>
            <button type="button" class="vh-oilup" onclick="vhOilUpload('<%=r[0]%>','<%=r[1].replace("'","\\'")%>', this)" title="Upload oil change document"><i class="fas fa-file-upload" aria-hidden="true"></i></button>
          </span></td>
          <td class="meta"><%=r[8].length()>0?r[8]:"&mdash;"%></td>
          <td><%=r[9].length()>0?r[9]:"&mdash;"%></td>
          <td class="meta"><%=r[10].length()>0?r[10]:"&mdash;"%></td>
          <td class="meta"><%=r[11].length()>0?r[11]:"&mdash;"%></td>
          <td><span class="pill <%=opPill%>"><span class="d"></span><%=r[14]%></span></td>
          <td><button type="button" class="vh-tgl<%="1".equals(r[18])?" on":""%>" onclick="vhRepair('<%=r[0]%>', this)" title="Toggle out-for-repair"><span class="kn"></span></button></td>
          <td><div class="vh-act">
            <button type="button" class="btn2 sm" onclick="vhEdit('<%=r[0]%>')">Edit</button>
            <button type="button" class="btn2 sm" onclick="vhHist('<%=r[0]%>','<%=r[1]%>')">History</button>
            <button type="button" class="btn2 sm" onclick="vhMaintOpen('<%=r[0]%>','<%=r[1]%>')">&#xFF0B; Maint</button>
          </div></td>
        </tr>
        <%}%>
      </tbody>
    </table>
    </div>
    <div class="tablefoot">
      <span id="showCount">Showing <%=rows.size()%> of <%=cntTotal%></span>
      <button type="button" class="btn2 sm" onclick="submitPageDataForm('<%=SubmitType.SEARCH%>','<%=_searchBean.getController()%>')">&#8635; Refresh</button>
    </div>
  </div>
</div>

<input type="file" id="vhDocFile" class="mvpx-filehide" accept="image/*,application/pdf,.pdf,.jpg,.jpeg,.png,.gif,.webp,.heic,.heif,.jfif" onchange="vhDocFileChanged()">

<div class="da-toast" id="daToast"></div>

<div class="vh-qr-modal" id="vhDocModal" onclick="if(event.target===this)vhDocModalClose()">
  <div class="vh-qr-card vh-doc-card" role="dialog" aria-label="Vehicle document">
    <button type="button" class="vh-qr-x" onclick="vhDocModalClose()" title="Close" aria-label="Close">&#10005;</button>
    <h4 id="vhDocModalTitle">Document</h4>
    <a class="vh-doc-open" id="vhDocModalOpen" href="#" target="_blank" rel="noopener">Open in new tab</a>
    <div class="vh-doc-body" id="vhDocModalBody"></div>
  </div>
</div>

<!-- VIN QR modal -->
<div class="vh-qr-modal" id="vhQrModal" onclick="if(event.target===this)vhVinQrClose()">
  <div class="vh-qr-card" role="dialog" aria-label="VIN QR code">
    <button type="button" class="vh-qr-x" onclick="vhVinQrClose()" title="Close" aria-label="Close">&#10005;</button>
    <h4 id="vhQrTitle">VIN QR</h4>
    <div class="vh-qr-sub" id="vhQrVin"></div>
    <div id="vhQrBox"></div>
  </div>
</div>

<!-- Print QR vehicle picker -->
<div class="vh-qr-modal" id="vhQrPrintModal" onclick="if(event.target===this)vhPrintQrClose()">
  <div class="vh-qr-card vh-qr-pick" role="dialog" aria-label="Select vehicles to print QR codes">
    <button type="button" class="vh-qr-x" onclick="vhPrintQrClose()" title="Close" aria-label="Close">&#10005;</button>
    <h4>Print VIN QR Codes</h4>
    <div class="vh-qr-sub">Operational &amp; Grounded vehicles only (VIN required). Check the vans to print.</div>
    <div class="vh-qr-pick-tools">
      <input type="search" id="vhQrPickQ" placeholder="Search van # or VIN…" oninput="vhPrintQrRender()" autocomplete="off">
      <button type="button" class="btn2 sm" onclick="vhPrintQrPreset('visible')">Visible list</button>
      <button type="button" class="btn2 sm" onclick="vhPrintQrPreset('all')">Select all</button>
      <button type="button" class="btn2 sm" onclick="vhPrintQrPreset('none')">Clear</button>
    </div>
    <div class="vh-qr-pick-list" id="vhQrPickList"></div>
    <div class="vh-qr-pick-foot">
      <span class="cnt" id="vhQrPickCnt">0 selected</span>
      <button type="button" class="btn2" onclick="vhPrintQrClose()">Cancel</button>
      <button type="button" class="btn2 primary" onclick="vhPrintQrBatch()">Print selected</button>
    </div>
  </div>
</div>

<!-- edit drawer: row edits stay on this page -->
<div class="vh-scrim" id="vhScrim" onclick="vhClose()"></div>
<div class="vh-drawer" id="vhDrawer">
  <h3>Edit Vehicle <span id="vhDrName"></span>
    <span class="vh-drbtns">
      <button class="btn2" onclick="vhClose()">Cancel</button>
      <button class="btn2 primary" id="vhSaveBtn" onclick="vhSave()">Save</button>
      <a href="javascript:void(0)" class="vh-full" onclick="submitPageDataForm('<%=SubmitType.BROWSE%>','<%=_searchBean.getController()%>', document.getElementById('vhId').value)">Full page &#8599;</a>
    </span>
    <button class="vh-x" onclick="vhClose()">&#10005;</button></h3>
  <input type="hidden" id="vhId">
  <div class="vh-scrollarea">
  <div class="vh-fgrid">
    <label><span class="vh-lbl">Vehicle Number<span class="vh-req">*</span></span><input id="vhNum"></label>
    <label>VIN<input id="vhVin" readonly style="opacity:.7;font-family:var(--font-mono,monospace);font-size:11.5px;letter-spacing:.02em"></label>
    <label><span class="vh-lbl">Vehicle Type<span class="vh-req">*</span></span><select id="vhType">
      <option value=""></option><option value="Rental">Rental</option><option value="Amazon-Owned">Amazon-Owned</option>
    </select></label>
    <label><span class="vh-lbl">License Plate<span class="vh-req">*</span></span><input id="vhPlate"></label>
    <label><span class="vh-lbl">Registered State<span class="vh-req">*</span></span><input id="vhState"></label>
    <label><span class="vh-lbl">Registration Expiry<span class="vh-req">*</span></span><input type="date" id="vhRegExp"></label>
    <label><span class="vh-lbl">Service Tier<span class="vh-req">*</span></span><select id="vhTier">
      <option value=""></option>
      <%_array = _mainUtil.getDataArray(_mainUtil.getServiceTier());for(int k=0; k<_array.length; k++) {%><option value="<%=_array[k][0]%>"><%=_array[k][1]%></option><%}%>
    </select></label>
    <label><span class="vh-lbl">Operational Status<span class="vh-req">*</span></span><select id="vhOp" onchange="vhOpChg()">
      <%_array = _mainUtil.getDataArray(_mainUtil.getOpertionalStatus());for(int k=0; k<_array.length; k++) {%><option value="<%=_array[k][0]%>"><%=_array[k][1]%></option><%}%>
    </select></label>
    <label>Rental Start<input type="date" id="vhRentS" onchange="vhDaysCalc()"></label>
    <label>Rental End<input type="date" id="vhRentE" onchange="vhDaysCalc()"></label>
    <label>Number of days Rented<input id="vhDays" readonly style="opacity:.85;font-family:var(--font-mono,monospace)" title="Calculated from rental start/end"></label>
    <label>Provider<input id="vhProv" list="vhProvList" placeholder="Provider" autocomplete="off"></label>
    <datalist id="vhProvList">
      <%for(String pv : provNames){%><option value="<%=pv%>"><%}%>
    </datalist>
    <label>Odometer<input type="number" id="vhOdometer" min="0" step="1" placeholder="Miles"></label>
    <label>Last Odometer Reported Date<input type="date" id="vhOdoDate"></label>
    <label>Tire Tread<select id="vhTread">
      <option value=""></option>
      <option value="NEW (10/32&quot;)">NEW (10/32&quot;)</option>
      <option value="GOOD (8/32&quot;)">GOOD (8/32&quot;)</option>
      <option value="Fair (6/32&quot;)">Fair (6/32&quot;)</option>
      <option value="Replace soon (4/32&quot;)">Replace soon (4/32&quot;)</option>
      <option value="Replace now (2/32&quot;)">Replace now (2/32&quot;)</option>
    </select></label>
    <label>Last Oil Change Mileage<input type="number" id="vhOilMileage" min="0" step="1" placeholder="Miles"></label>
    <label>Last Oil Change Date<input type="date" id="vhOilDate"></label>
  </div>
  <label id="vhReasonWrap" style="display:none"><span class="vh-lbl">Reason (required when grounding)<span class="vh-req">*</span></span><textarea id="vhReason" rows="2"></textarea></label>
  </div>
</div>

<!-- history drawer: grounded reasons + repair flips from VEHICLETRANS -->
<div class="vh-drawer vh-mid" id="vhHxDrawer">
  <h3>Maintenance History <span id="vhHxName"></span><button class="vh-x" onclick="vhClose()">&#10005;</button></h3>
  <div id="vhHxBody" class="vh-hxbody vh-scrollarea"></div>
</div>

<!-- maintenance drawer: type cards + structured details (vehicle_maintenance) -->
<div class="vh-drawer vh-wide" id="vhMtDrawer">
  <h3><span id="vhMtTitle">Maintenance</span> <span id="vhMtName"></span>
    <span class="vh-cur" id="vhMtCurSt"></span>
    <span class="vh-drbtns">
      <button class="btn2" onclick="vhClose()">Cancel</button>
      <button class="btn2 primary" id="vhMtSaveBtn" onclick="vhMaintSave()">Save Maintenance</button>
    </span>
    <button class="vh-x" onclick="vhClose()">&#10005;</button></h3>
  <input type="hidden" id="vhMtId">
  <input type="hidden" id="vhMtLogId">
  <div class="vh-scrollarea">
    <div class="vh-step">Step 1 &middot; Select maintenance type</div>
    <div class="vh-mtypes" id="vhMtTypes">
      <%List _mtList = _searchBean.getTransMap() == null ? new ArrayList()
            : (List) _searchBean.getTransMap().get("maintTypes");
        if (_mtList == null) _mtList = new ArrayList();
        for (int mi = 0; mi < _mtList.size(); mi++) {
            List mt = (List) _mtList.get(mi);
            String mtId = mt.get(0) == null ? "" : mt.get(0).toString().trim();
            String mtNm = mt.get(1) == null ? "" : mt.get(1).toString().trim();
            String mtCd = mt.get(2) == null ? "" : mt.get(2).toString().trim();
            String mtCg = mt.get(3) == null ? "" : mt.get(3).toString().trim();
            String mtIc = mt.get(4) == null ? "" : mt.get(4).toString().trim();
            String _mtKey = (mtNm + " " + mtCg).toLowerCase();
            String mtFa = "fa-wrench";
            if      (_mtKey.contains("oil"))        mtFa = "fa-tint";
            else if (_mtKey.contains("tire") || _mtKey.contains("flat")) mtFa = "fa-life-ring";
            else if (_mtKey.contains("tow"))        mtFa = "fa-truck";
            else if (_mtKey.contains("jump") || _mtKey.contains("battery") || _mtKey.contains("boost")) mtFa = "fa-bolt";
            else if (_mtKey.contains("lock"))       mtFa = "fa-key";
            else if (_mtKey.contains("roadside"))   mtFa = "fa-phone";
            else if (_mtKey.contains("glass") || _mtKey.contains("windshield")) mtFa = "fa-car";
            else if (_mtKey.contains("diagnos") || _mtKey.contains("engine")) mtFa = "fa-microchip";
            else if (_mtKey.contains("a/c") || _mtKey.contains("hvac")) mtFa = "fa-snowflake";
            else if (_mtKey.contains("electric")) mtFa = "fa-plug";
            else if (_mtKey.contains("recall"))    mtFa = "fa-exclamation-triangle";
            else if (_mtKey.contains("warranty"))  mtFa = "fa-shield-alt";
            else if (_mtKey.contains("fluid"))     mtFa = "fa-flask";
            else if (_mtKey.contains("wiper") || _mtKey.contains("bulb")) mtFa = "fa-lightbulb";
            else if (_mtKey.contains("align"))     mtFa = "fa-crosshairs";
            else if (_mtKey.contains("detail") || _mtKey.contains("clean")) mtFa = "fa-magic";
            else if (_mtKey.contains("scheduled") || _mtKey.contains("preventive")) mtFa = "fa-calendar-check";
            else if (_mtKey.contains("inspect"))   mtFa = "fa-clipboard-check";
            else if (_mtKey.contains("brake"))     mtFa = "fa-compact-disc";
            else if (_mtKey.contains("body"))      mtFa = "fa-car";
            else if ("RO".equalsIgnoreCase(mtNm) || "RO".equalsIgnoreCase(mtCd)) mtFa = "fa-file-invoice";%>
      <div class="vh-mtype" data-id="<%=mtId%>" data-t="<%=mtNm%>" data-code="<%=mtCd%>" data-c="<%=mtCg%>" onclick="vhMtPick(this)"><span class="ic"><i class="fas <%=mtFa%>" aria-hidden="true"></i></span><b><%=mtNm%></b><small><%=mtCg%></small></div>
      <%}%>
    </div>

    <div class="vh-step"><i class="fas fa-wrench" aria-hidden="true"></i> Maintenance details</div>
    <div class="vh-fgrid">
      <label>Shop<select id="vhMtShopSel" onchange="vhMtShopChg()">
        <option value="">- Select shop -</option>
        <option value="__new">&#xFF0B; Add new shop&hellip;</option>
      </select></label>
      <label id="vhMtShopNewWrap" style="display:none">New shop name<input id="vhMtShopNew" placeholder="Shop name"></label>
    </div>
    <div class="vh-fgrid vh-fgrid3">
      <label><span class="vh-lbl">Service date<span class="vh-req">*</span></span><input type="date" id="vhMtSvcDate"></label>
      <label>Next service<input type="date" id="vhMtNextSvc"></label>
      <label>Follow-up<input type="date" id="vhMtFollowUp"></label>
      <label>Assigned<select id="vhMtAssigned"><option value=""></option></select></label>
      <label>Next oil change due<select id="vhMtOilDays" onchange="vhMtOilChg()">
        <option value=""></option><option value="30">30 days</option><option value="45">45 days</option>
        <option value="60">60 days</option><option value="90">90 days</option>
        <option value="__new">&#xFF0B; Add new&hellip;</option>
      </select><input id="vhMtOilNew" placeholder="e.g. 120 days" style="display:none;margin-top:4px"></label>
      <label>RO number<input id="vhMtRo" placeholder="RO #"></label>
      <label>RO date<input type="date" id="vhMtRoDate"></label>
      <label>RO document
        <input type="file" id="vhMtRoFile" accept="image/*,application/pdf,.pdf,.jpg,.jpeg,.png,.gif,.webp,.heic,.heif"
               onchange="(function(i){var l=document.getElementById('vhMtRoFileLbl');if(l)l.textContent=i.files&&i.files[0]?i.files[0].name:'';})(this)">
        <span id="vhMtRoFileLbl" style="display:block;font-size:11px;color:#64748b;margin-top:4px;font-weight:500;"></span>
      </label>
      <label>Oil change document
        <input type="file" id="vhMtOilFile" accept="image/*,application/pdf,.pdf,.jpg,.jpeg,.png,.gif,.webp,.heic,.heif"
               onchange="(function(i){var l=document.getElementById('vhMtOilFileLbl');if(l)l.textContent=i.files&&i.files[0]?i.files[0].name:'';})(this)">
        <span id="vhMtOilFileLbl" style="display:block;font-size:11px;color:#64748b;margin-top:4px;font-weight:500;"></span>
      </label>
      <label>Other document
        <input type="file" id="vhMtOtherFile" accept="image/*,application/pdf,.pdf,.jpg,.jpeg,.png,.gif,.webp,.heic,.heif"
               onchange="(function(i){var l=document.getElementById('vhMtOtherFileLbl');if(l)l.textContent=i.files&&i.files[0]?i.files[0].name:'';})(this)">
        <span id="vhMtOtherFileLbl" style="display:block;font-size:11px;color:#64748b;margin-top:4px;font-weight:500;"></span>
      </label>
      <label>Vehicle status<select id="vhMtVehSt">
        <option value="">No change</option><option value="Operational">Operational</option><option value="Grounded">Grounded</option>
      </select></label>
      <label>Job status<select id="vhMtJobSt">
        <option value="Open">Open</option><option value="In Progress">In Progress</option><option value="Completed">Completed</option>
      </select></label>
      <label>Parts replaced<input id="vhMtParts" placeholder="Parts"></label>
    </div>
    <label>Description / notes<textarea id="vhMtNotes" rows="3"></textarea></label>
  </div>
</div>

<!-- Excel-style bulk edit for odometer / oil / rental -->
<div class="vh-scrim vh-grid-scrim" id="vhGridScrim" onclick="vhGridClose()"></div>
<div class="vh-grid-panel" id="vhGridPanel" role="dialog" aria-label="Grid edit vehicles">
  <div class="vh-grid-hd">
    <h3>Grid Edit</h3>
    <span class="vh-grid-meta" id="vhGridMeta">Uses the same filters as the list</span>
    <div class="vh-grid-acts">
      <button type="button" class="btn2" onclick="vhGridClose()">Cancel</button>
      <button type="button" class="btn2 primary" id="vhGridSaveBtn" onclick="vhGridSave()">Save changes</button>
    </div>
  </div>
  <div class="vh-grid-body">
    <table class="vh-grid-tbl">
      <thead>
        <tr>
          <th class="vh-sticky">Vehicle Number</th>
          <th>Odometer</th>
          <th>Last Odometer Reported Date</th>
          <th>Tire Tread</th>
          <th>Last Oil Change Mileage</th>
          <th>Last Oil Change Date</th>
          <th>Rental Start</th>
          <th>Rental End</th>
          <th>Provider</th>
          <th>Op Status</th>
        </tr>
      </thead>
      <tbody id="vhGridRows"></tbody>
    </table>
    <datalist id="vhGridProvList">
      <%for(String pv : provNames){%><option value="<%=pv%>"><%}%>
    </datalist>
  </div>
</div>

<script>
var VH_OP_OPTS = [
<%
  _array = _mainUtil.getDataArray(_mainUtil.getOpertionalStatus());
  for (int oi = 0; oi < _array.length; oi++) {
    String ov = _array[oi][0] == null ? "" : _array[oi][0].replace("\\","\\\\").replace("'","\\'");
    String ot = _array[oi][1] == null ? "" : _array[oi][1].replace("\\","\\\\").replace("'","\\'");
%>
  {v:'<%=ov%>',t:'<%=ot%>'}<%=oi + 1 < _array.length ? "," : ""%>
<% } %>
];
var VH_PROV_OPTS = [
<% for (int pi = 0; pi < provNames.size(); pi++) {
     String pv = provNames.get(pi).replace("\\","\\\\").replace("'","\\'");
%>
  '<%=pv%>'<%=pi + 1 < provNames.size() ? "," : ""%>
<% } %>
];
var VH_GRID_DATA = [
<% for (int gi = 0; gi < rows.size(); gi++) {
     String[] gr = rows.get(gi);
     String gNum = gr[1] == null ? "" : gr[1].replace("\\","\\\\").replace("'","\\'");
     String gVin = gr[2] == null ? "" : gr[2].replace("\\","\\\\").replace("'","\\'");
     String gProv = gr[13] == null ? "" : gr[13].replace("\\","\\\\").replace("'","\\'");
     String gOp = gr[14] == null ? "" : gr[14].replace("\\","\\\\").replace("'","\\'");
     String gTread = gr[6] == null ? "" : gr[6].replace("\\","\\\\").replace("'","\\'").replace("\"","\\x22");
%>
  {id:'<%=gr[0]%>',num:'<%=gNum%>',vin:'<%=gVin%>',regExp:'<%=gr[3]%>',odometer:'<%=gr[4]%>',odoDate:'<%=gr[5]%>',tireTread:'<%=gTread%>',oilMileage:'<%=gr[7]%>',oilDate:'<%=gr[8]%>',rentS:'<%=gr[10]%>',rentE:'<%=gr[11]%>',prov:'<%=gProv%>',op:'<%=gOp%>'}<%=gi + 1 < rows.size() ? "," : ""%>
<% } %>
];
</script>

<script>
mvpxListInit({
  ctrl: '<%=_searchBean.getController()%>',
  from: '<%=_searchBean.getSrhFromDate()%>',
  to:   '<%=_searchBean.getSrhToDate()%>',
  filters: [
    { id:'filterNum',  key:'num',  label:'Vehicle #',   mode:'exact' },
    { id:'filterTier', key:'tier', label:'Tier',        mode:'exact' },
    { id:'filterProv', key:'prov', label:'Provider',    mode:'exact' },
    { id:'filterOp',   key:'op',   label:'Op Status',   mode:'exact' },
    { id:'filterSt',   key:'st',   label:'Status',      mode:'exact' },
    { id:'filterRep', key:'rep',  label:'Repair',      mode:'exact' }
  ],
  cardHtml: vhMobileCard
});
/* default filters: Operational + Active + Repair all */
(function vhApplyDefaults(){
  var op = document.getElementById('filterOp');
  var st = document.getElementById('filterSt');
  var rp = document.getElementById('filterRep');
  if (op) op.value = '<%=defOpVal.replace("'", "\\'")%>';
  if (st && !st.value) st.value = 'active';
  if (rp) rp.value = '';
  mvpxApplyFilters();
})();
var _vhClearFilter = window.mvpxClearFilter;
window.mvpxClearFilter = function(id) {
  if (id === 'filterOp') {
    mvpxSetFilterValue('filterOp', '<%=defOpVal.replace("'", "\\'")%>');
    mvpxApplyFilters();
    return;
  }
  if (typeof _vhClearFilter === 'function') _vhClearFilter(id);
};

/* count lines double as one-tap filters */
function vhChip(selId, val) {
  var s = document.getElementById(selId);
  if (!s) return;
  if (s.value === val) {
    s.value = (selId === 'filterOp') ? '<%=defOpVal.replace("'", "\\'")%>' : '';
  } else {
    s.value = val;
  }
  mvpxApplyFilters();
}
/* show/hide the summary cards; the auto-fit pager reclaims the space */
function vhSummary() {
  var cards = document.querySelector('.vh-cards'), btn = document.getElementById('vhSumBtn');
  var hidden = cards.style.display === 'none';
  cards.style.display = hidden ? '' : 'none';
  btn.textContent = hidden ? 'Hide summary' : 'Show summary';
  if (typeof mvpxFitStart === 'function') mvpxFitStart();
}
/* scoped card line: op status + a second filter together */
function vhChip2(opVal, selId, val) {
  var op = document.getElementById('filterOp'), s = document.getElementById(selId);
  if (!op || !s) return;
  if (op.value === opVal && s.value === val) { mvpxSetFilterValue(op, '<%=defOpVal.replace("'", "\\'")%>'); mvpxSetFilterValue(s, ''); }
  else { mvpxSetFilterValue(op, opVal); mvpxSetFilterValue(s, val); }
  mvpxApplyFilters();
}
/* out-for-repair card line: repair flag + a second filter together */
function vhChip2r(selId, val) {
  var rp = document.getElementById('filterRep'), s = document.getElementById(selId);
  if (!rp || !s) return;
  if (rp.value === '1' && s.value === val) { mvpxSetFilterValue(rp, ''); mvpxSetFilterValue(s, ''); }
  else { mvpxSetFilterValue(rp, '1'); mvpxSetFilterValue(s, val); }
  mvpxApplyFilters();
}
function vhChipReset() {
  ['filterNum','filterTier','filterProv'].forEach(function(id){
    mvpxSetFilterValue(id, '');
  });
  var op = document.getElementById('filterOp');
  var st = document.getElementById('filterSt');
  var rp = document.getElementById('filterRep');
  if (op) {
    var want = '<%=defOpVal.replace("'", "\\'")%>';
    var next = '';
    for (var i = 0; i < op.options.length; i++) {
      if (op.options[i].value === want || op.options[i].value.indexOf('oper') === 0) {
        next = op.options[i].value; break;
      }
    }
    mvpxSetFilterValue(op, next);
  }
  if (st) mvpxSetFilterValue(st, 'active');
  if (rp) mvpxSetFilterValue(rp, '');
  mvpxApplyFilters();
}

/* shared ajax for the drawers */
function vhAjax(params, cb) {
  var body = new URLSearchParams();
  body.append('submitType', '<%=SubmitType.DYNAMIC%>');
  body.append('controller', '<%=_searchBean.getController()%>');
  Object.keys(params).forEach(function(k){ body.append(k, params[k]); });
  ['entityID','loginUser','loginUserID','loginUserRoles','loginUserDisplayName'].forEach(function(k){
    var el = document.getElementById(k); if (el) body.append(k, el.value);
  });
  fetch('../servlet/MVPGServlet', { method:'POST', headers:{'Content-Type':'application/x-www-form-urlencoded'}, body: body.toString() })
    .then(function(r){ return r.text(); })
    .then(cb)
    .catch(function(){ mvpxToast('Request failed', false); });
}
function mdyToIso(v) {
  var p = (v || '').split('/');
  return p.length === 3 ? p[2] + '-' + p[0] + '-' + p[1] : '';
}
function isoToMdy(v) {
  var p = (v || '').split('-');
  return p.length === 3 ? p[1] + '/' + p[2] + '/' + p[0] : '';
}
function vhSetSel(id, val) {
  var s = document.getElementById(id);
  if (val && !Array.prototype.some.call(s.options, function(o){ return o.value === val; })) {
    var o = document.createElement('option'); o.value = val; o.text = val; s.add(o);
  }
  s.value = val || '';
}

/* row click: edit in a drawer on this page */
function vhEdit(id) {
  vhAjax({ requestType:'vehGet', recordID:id }, function(resp){
    var d; try { d = JSON.parse(resp); } catch(e) { mvpxToast('Could not load vehicle', false); return; }
    document.getElementById('vhId').value = id;
    document.getElementById('vhDrName').textContent = d.num;
    document.getElementById('vhNum').value = d.num;
    document.getElementById('vhVin').value = d.vin;
    vhSetSel('vhType', d.type);
    document.getElementById('vhPlate').value = d.plate;
    document.getElementById('vhState').value = d.state;
    document.getElementById('vhRegExp').value = mdyToIso(d.regExp);
    vhSetSel('vhTier', d.tier);
    document.getElementById('vhOp').value = d.op;
    document.getElementById('vhRentS').value = mdyToIso(d.rentS);
    document.getElementById('vhRentE').value = mdyToIso(d.rentE);
    document.getElementById('vhProv').value = d.prov || '';
    vhDaysCalc();
    document.getElementById('vhOdometer').value = d.odometer || '';
    document.getElementById('vhOdoDate').value = mdyToIso(d.odoDate);
    vhSetSel('vhTread', d.tireTread || '');
    document.getElementById('vhOilMileage').value = d.oilMileage || '';
    document.getElementById('vhOilDate').value = mdyToIso(d.oilDate);
    document.getElementById('vhReason').value = '';
    vhOpChg();
    document.getElementById('vhHxDrawer').classList.remove('on');
    document.getElementById('vhScrim').classList.add('on');
    document.getElementById('vhDrawer').classList.add('on');
  });
}
function vhOpChg() {
  document.getElementById('vhReasonWrap').style.display =
    document.getElementById('vhOp').value === '1' ? '' : 'none';
}
function vhDaysCalc() {
  var sEl = document.getElementById('vhRentS');
  var eEl = document.getElementById('vhRentE');
  var dEl = document.getElementById('vhDays');
  if (!sEl || !dEl) return;
  var s = sEl.value, e = eEl ? eEl.value : '';
  if (!s) { dEl.value = ''; return; }
  var start = new Date(s + 'T00:00:00');
  var end = e ? new Date(e + 'T00:00:00') : new Date();
  if (isNaN(start.getTime()) || isNaN(end.getTime())) { dEl.value = ''; return; }
  var days = Math.round((end - start) / 86400000);
  dEl.value = days < 0 ? '0' : String(days);
}
function vhOpPillClass(opTxt) {
  var op = (opTxt || '').toLowerCase();
  if (op.indexOf('oper') === 0) return 'green';
  if (op.indexOf('grounded') >= 0) return 'red';
  if (op.indexOf('repair') >= 0) return 'amber';
  if (op.length) return 'slate';
  return 'slate';
}
function vhApplyNumOpColor(tr, opTxt) {
  if (!tr) return;
  var td = tr.querySelector('td.nm');
  if (!td) return;
  td.className = 'nm vh-op-' + vhOpPillClass(opTxt);
}
function vhClose() {
  document.getElementById('vhDrawer').classList.remove('on');
  document.getElementById('vhHxDrawer').classList.remove('on');
  document.getElementById('vhMtDrawer').classList.remove('on');
  document.getElementById('vhScrim').classList.remove('on');
}

/* + Maintenance: type cards + structured details */
var VH_MT = { type:'', cat:'', id:'', code:'' };
var VH_MT_FROMHX = false;
function vhMtPick(el) {
  document.querySelectorAll('.vh-mtype').forEach(function(c){ c.classList.remove('on'); });
  el.classList.add('on');
  VH_MT.type = el.dataset.t;
  VH_MT.cat = el.dataset.c;
  VH_MT.id = el.dataset.id || '';
  VH_MT.code = el.dataset.code || '';
}
function vhMtPickByIdOrCode(tid, code) {
  var hit = null;
  document.querySelectorAll('.vh-mtype').forEach(function(c){
    if ((tid && c.dataset.id === tid) || (!hit && code && c.dataset.code === code)) hit = c;
  });
  if (hit) vhMtPick(hit);
}
function vhMtShopChg() {
  document.getElementById('vhMtShopNewWrap').style.display =
    document.getElementById('vhMtShopSel').value === '__new' ? '' : 'none';
}
function vhMtShopVal() {
  var v = document.getElementById('vhMtShopSel').value;
  return v === '__new' ? document.getElementById('vhMtShopNew').value.trim() : v;
}
function vhMtOilChg() {
  document.getElementById('vhMtOilNew').style.display =
    document.getElementById('vhMtOilDays').value === '__new' ? '' : 'none';
}
function vhMtOilVal() {
  var v = document.getElementById('vhMtOilDays').value;
  return v === '__new' ? document.getElementById('vhMtOilNew').value.trim() : v;
}
function vhMtLoadShops(current) {
  vhAjax({ requestType:'vehShops' }, function(resp){
    try {
      var shops = JSON.parse(resp), sel = document.getElementById('vhMtShopSel');
      var h = '<option value="">- Select shop -</option>';
      var found = false;
      shops.forEach(function(s){
        if (s === current) found = true;
        h += '<option value="' + s + '">' + s + '</option>';
      });
      if (current && !found) { h += '<option value="' + current + '">' + current + '</option>'; found = true; }
      h += '<option value="__new">&#xFF0B; Add new shop&hellip;</option>';
      sel.innerHTML = h;
      sel.value = current || '';
      vhMtShopChg();
    } catch(e) { }
  });
}
function vhMtLoadDispatchers(current) {
  vhAjax({ requestType:'vehDispatchers' }, function(resp){
    try {
      var list = JSON.parse(resp), sel = document.getElementById('vhMtAssigned');
      var loginEl = document.getElementById('loginUser');
      var loginUser = loginEl ? loginEl.value : '';
      var dispEl = document.getElementById('loginUserDisplayName');
      var loginNm = dispEl && dispEl.value ? dispEl.value : loginUser;
      var h = '<option value=""></option>', found = false, defNm = '';
      list.forEach(function(n){
        var nm = (n && typeof n === 'object') ? (n.nm || n.id || '') : n;
        var user = (n && typeof n === 'object') ? (n.id || nm) : n;
        if (!nm) return;
        if (nm === current) found = true;
        if (user === loginUser || nm === loginNm) defNm = nm;
        h += '<option value="' + nm + '">' + nm + (user && user !== nm ? ' ('+user+')' : '') + '</option>';
      });
      if (current && !found) h += '<option value="' + current + '">' + current + '</option>';
      sel.innerHTML = h;
      sel.value = current || defNm || '';
    } catch(e) { }
  });
}
function vhMtShowCurSt(id) {
  document.getElementById('vhMtCurSt').textContent = '';
  vhAjax({ requestType:'vehGet', recordID:id }, function(resp){
    try {
      var d = JSON.parse(resp);
      var opSel = document.getElementById('vhOp');
      var opTxt = '';
      Array.prototype.forEach.call(opSel.options, function(o){ if (o.value === d.op) opTxt = o.text; });
      document.getElementById('vhMtCurSt').textContent = 'CURRENT: ' + (opTxt || d.op).toUpperCase()
        + (d.rep === '1' ? ' \u00B7 OUT FOR REPAIR' : '');
    } catch(e) { }
  });
}
function vhMaintOpen(id, name) {
  VH_MT_FROMHX = false;
  document.getElementById('vhMtTitle').textContent = 'Log Maintenance';
  document.getElementById('vhMtId').value = id;
  document.getElementById('vhMtLogId').value = '';
  document.getElementById('vhMtName').textContent = name;
  VH_MT.type = ''; VH_MT.cat = ''; VH_MT.id = ''; VH_MT.code = '';
  document.querySelectorAll('.vh-mtype').forEach(function(c){ c.classList.remove('on'); });
  var t = new Date();
  document.getElementById('vhMtSvcDate').value = t.getFullYear() + '-'
    + ('0' + (t.getMonth() + 1)).slice(-2) + '-' + ('0' + t.getDate()).slice(-2);
  ['vhMtNextSvc','vhMtFollowUp','vhMtRo','vhMtRoDate','vhMtParts','vhMtNotes','vhMtShopNew'].forEach(function(k){
    var el = document.getElementById(k); if (el) el.value = '';
  });
  var roFile = document.getElementById('vhMtRoFile');
  if (roFile) roFile.value = '';
  var roLbl = document.getElementById('vhMtRoFileLbl');
  if (roLbl) roLbl.textContent = '';
  var oilFile = document.getElementById('vhMtOilFile');
  if (oilFile) oilFile.value = '';
  var oilLbl = document.getElementById('vhMtOilFileLbl');
  if (oilLbl) oilLbl.textContent = '';
  var otherFile = document.getElementById('vhMtOtherFile');
  if (otherFile) otherFile.value = '';
  var otherLbl = document.getElementById('vhMtOtherFileLbl');
  if (otherLbl) otherLbl.textContent = '';
  document.getElementById('vhMtOilDays').value = '';
  document.getElementById('vhMtOilNew').value = ''; document.getElementById('vhMtOilNew').style.display = 'none';
  document.getElementById('vhMtVehSt').value = '';
  document.getElementById('vhMtJobSt').value = 'Open';
  var disp = document.getElementById('loginUserDisplayName');
  vhMtLoadShops('');
  vhMtLoadDispatchers(disp ? disp.value : '');
  vhMtShowCurSt(id);
  document.getElementById('vhDrawer').classList.remove('on');
  document.getElementById('vhHxDrawer').classList.remove('on');
  document.getElementById('vhScrim').classList.add('on');
  document.getElementById('vhMtDrawer').classList.add('on');
}
/* edit an OPEN maintenance record from the history drawer */
function vhMaintEditRow(idx) {
  var rec = window.VH_HX_RECS ? window.VH_HX_RECS[idx] : null;
  if (!rec) return;
  var vehId = document.getElementById('vhMtId').value || window.VH_HX_VEHID;
  VH_MT_FROMHX = true;
  document.getElementById('vhMtTitle').textContent = 'Update Maintenance';
  document.getElementById('vhMtId').value = window.VH_HX_VEHID;
  document.getElementById('vhMtLogId').value = rec.id;
  document.getElementById('vhMtName').textContent = window.VH_HX_VEHNAME;
  vhMtPickByIdOrCode(rec.tid, rec.code);
  document.getElementById('vhMtSvcDate').value = mdyToIso(rec.d);
  document.getElementById('vhMtNextSvc').value = mdyToIso(rec.nextSvc);
  document.getElementById('vhMtFollowUp').value = mdyToIso(rec.followUp);
  document.getElementById('vhMtRo').value = rec.ro;
  document.getElementById('vhMtParts').value = rec.parts;
  document.getElementById('vhMtNotes').value = rec.m;
  if (['30','45','60','90'].indexOf(rec.days) >= 0) {
    document.getElementById('vhMtOilDays').value = rec.days;
    document.getElementById('vhMtOilNew').value = ''; document.getElementById('vhMtOilNew').style.display = 'none';
  } else if (rec.days && rec.days.length) {
    document.getElementById('vhMtOilDays').value = '__new';
    document.getElementById('vhMtOilNew').value = rec.days; document.getElementById('vhMtOilNew').style.display = '';
  } else {
    document.getElementById('vhMtOilDays').value = '';
    document.getElementById('vhMtOilNew').value = ''; document.getElementById('vhMtOilNew').style.display = 'none';
  }
  document.getElementById('vhMtVehSt').value = '';
  document.getElementById('vhMtJobSt').value = 'Open';
  document.getElementById('vhMtShopNew').value = '';
  vhMtLoadShops(rec.shop);
  vhMtLoadDispatchers(rec.asg);
  vhMtShowCurSt(window.VH_HX_VEHID);
  document.getElementById('vhHxDrawer').classList.remove('on');
  document.getElementById('vhScrim').classList.add('on');
  document.getElementById('vhMtDrawer').classList.add('on');
}
function vhMaintSave() {
  var id = document.getElementById('vhMtId').value;
  var logId = document.getElementById('vhMtLogId').value;
  var btn = document.getElementById('vhMtSaveBtn');
  if (!VH_MT.type) { mvpxToast('Pick a maintenance type (Step 1)', false); return; }
  if (!document.getElementById('vhMtSvcDate').value) { mvpxToast('Service date is required', false); return; }
  var roNum = document.getElementById('vhMtRo').value.trim();
  var roFile = document.getElementById('vhMtRoFile');
  var oilFile = document.getElementById('vhMtOilFile');
  var otherFile = document.getElementById('vhMtOtherFile');
  var hasRoFile = roFile && roFile.files && roFile.files[0];
  var hasOilFile = oilFile && oilFile.files && oilFile.files[0];
  var hasOtherFile = otherFile && otherFile.files && otherFile.files[0];
  if (hasRoFile && !roNum) { mvpxToast('Enter RO number before uploading the RO document', false); return; }
  /* base64 + form-urlencoded expands ~50%; Tomcat maxPostSize is 100 MB */
  var VH_DOC_MAX = 50 * 1024 * 1024;
  if (hasRoFile && roFile.files[0].size > VH_DOC_MAX) {
    mvpxToast('RO PDF is too large (max 50 MB). Compress or split the file.', false); return;
  }
  if (hasOilFile && oilFile.files[0].size > VH_DOC_MAX) {
    mvpxToast('Oil document is too large (max 50 MB). Compress or split the file.', false); return;
  }
  if (hasOtherFile && otherFile.files[0].size > VH_DOC_MAX) {
    mvpxToast('Other document is too large (max 50 MB). Compress or split the file.', false); return;
  }
  var vhDocTotal = (hasRoFile ? roFile.files[0].size : 0)
    + (hasOilFile ? oilFile.files[0].size : 0)
    + (hasOtherFile ? otherFile.files[0].size : 0);
  if (vhDocTotal > 70 * 1024 * 1024) {
    mvpxToast('Total attachments are too large. Save one file up to 50 MB at a time.', false); return;
  }
  btn.disabled = true;
  var vehSt = document.getElementById('vhMtVehSt').value;
  var params = {
    requestType: logId ? 'vehMaintUpd' : 'vehMaint', recordID:id,
    mType:  VH_MT.type,
    mCat:   VH_MT.cat,
    mTypeId: VH_MT.id,
    mCode:  VH_MT.code,
    shop:   vhMtShopVal(),
    svcDate: isoToMdy(document.getElementById('vhMtSvcDate').value),
    nextSvc: isoToMdy(document.getElementById('vhMtNextSvc').value),
    followUp: isoToMdy(document.getElementById('vhMtFollowUp').value),
    assigned: document.getElementById('vhMtAssigned').value,
    oilDays: vhMtOilVal(),
    roNum:  roNum,
    roDate: isoToMdy(document.getElementById('vhMtRoDate').value),
    vehSt:  vehSt,
    jobSt:  document.getElementById('vhMtJobSt').value,
    parts:  document.getElementById('vhMtParts').value.trim(),
    notes:  document.getElementById('vhMtNotes').value.trim()
  };
  if (logId) params.logID = logId;

  function sendSave() {
    vhAjax(params, function(resp){
      btn.disabled = false;
      var m = /<mesg>([^<]*)<\/mesg>/.exec(resp);
      if (resp.indexOf('<status>true') >= 0) {
        if (vehSt) {
          var tr = document.querySelector('#ciRows tr[data-id="' + id + '"]');
          if (tr) {
            var pillCls = vehSt === 'Operational' ? 'green' : 'red';
            tr.querySelectorAll('td')[10].innerHTML = '<span class="pill ' + pillCls + '"><span class="d"></span>' + vehSt + '</span>';
            tr.dataset.op = vehSt.toLowerCase();
            vhApplyNumOpColor(tr, vehSt);
          }
        }
        var rp = /<ropath>([^<]*)<\/ropath>/.exec(resp);
        if (rp && rp[1]) vhRoMarkRow(id, rp[1]);
        var op = /<oilpath>([^<]*)<\/oilpath>/.exec(resp);
        if (op && op[1]) vhOilMarkRow(id, op[1]);
        vhClose();
        mvpxToast(m && m[1] ? m[1] : 'Maintenance logged', true);
        if (VH_MT_FROMHX) vhHist(window.VH_HX_VEHID, window.VH_HX_VEHNAME);
      } else {
        mvpxToast(m && m[1] ? m[1] : 'Save failed', false);
      }
    });
  }

  function readFile(file, cb) {
    vhPrepFile(file, function(data, name){ cb(data, name); });
  }

  if (hasRoFile || hasOilFile || hasOtherFile) {
    var pending = (hasRoFile ? 1 : 0) + (hasOilFile ? 1 : 0) + (hasOtherFile ? 1 : 0);
    function doneOne() {
      pending--;
      if (pending <= 0) sendSave();
    }
    if (hasRoFile) {
      readFile(roFile.files[0], function(data, name){
        params.roBase64 = data; params.roFileName = name; doneOne();
      });
    }
    if (hasOilFile) {
      readFile(oilFile.files[0], function(data, name){
        params.oilBase64 = data; params.oilFileName = name; doneOne();
      });
    }
    if (hasOtherFile) {
      readFile(otherFile.files[0], function(data, name){
        params.otherBase64 = data; params.otherFileName = name; doneOne();
      });
    }
  } else {
    sendSave();
  }
}
function vhSave() {
  var id = document.getElementById('vhId').value;
  var btn = document.getElementById('vhSaveBtn');
  btn.disabled = true;
  vhAjax({
    requestType:'vehSave', recordID:id,
    num:   document.getElementById('vhNum').value.trim(),
    type:  document.getElementById('vhType').value,
    plate: document.getElementById('vhPlate').value.trim(),
    state: document.getElementById('vhState').value.trim(),
    regExp: isoToMdy(document.getElementById('vhRegExp').value),
    tier:  document.getElementById('vhTier').value,
    op:    document.getElementById('vhOp').value,
    rentS: isoToMdy(document.getElementById('vhRentS').value),
    rentE: isoToMdy(document.getElementById('vhRentE').value),
    prov:  document.getElementById('vhProv').value.trim(),
    odometer: document.getElementById('vhOdometer').value.trim(),
    odoDate: isoToMdy(document.getElementById('vhOdoDate').value),
    tireTread: document.getElementById('vhTread').value,
    oilMileage: document.getElementById('vhOilMileage').value.trim(),
    oilDate: isoToMdy(document.getElementById('vhOilDate').value),
    comments: document.getElementById('vhReason').value.trim()
  }, function(resp){
    btn.disabled = false;
    var m = /<mesg>([^<]*)<\/mesg>/.exec(resp);
    if (resp.indexOf('<status>true') >= 0) {
      vhRowRefresh(id);
      vhClose();
      mvpxToast(m && m[1] ? m[1] : 'Saved', true);
    } else {
      mvpxToast(m && m[1] ? m[1] : 'Save failed', false);
    }
  });
}
/* update the visible row without reloading (counts refresh on next load) */
function vhRowRefresh(id) {
  var tr = document.querySelector('#ciRows tr[data-id="' + id + '"]');
  if (!tr) return;
  var tds = tr.querySelectorAll('td');
  var num = document.getElementById('vhNum').value.trim();
  var tier = document.getElementById('vhTier').value;
  var opSel = document.getElementById('vhOp');
  var opTxt = opSel.options[opSel.selectedIndex] ? opSel.options[opSel.selectedIndex].text : '';
  tds[0].querySelector('a').textContent = num;
  var regIso = document.getElementById('vhRegExp').value;
  var regMdy = isoToMdy(regIso);
  var regDt = tds[2].querySelector('.vh-regdt');
  if (regDt) {
    regDt.textContent = regMdy || '\u2014';
    var warn = vhRegIsWarn(regMdy);
    regDt.classList.toggle('warn', warn);
    tr.classList.toggle('vh-reg-warn', warn);
  } else {
    tds[2].textContent = regMdy || '\u2014';
  }
  tds[3].textContent = document.getElementById('vhOdometer').value.trim() || '\u2014';
  tds[4].textContent = isoToMdy(document.getElementById('vhOdoDate').value) || '\u2014';
  tds[5].textContent = document.getElementById('vhTread').value || '\u2014';
  var oilSpan = tds[6].querySelector('.vh-oilcell span') || tds[6];
  if (oilSpan && oilSpan !== tds[6]) oilSpan.textContent = document.getElementById('vhOilMileage').value.trim() || '\u2014';
  else tds[6].textContent = document.getElementById('vhOilMileage').value.trim() || '\u2014';
  tds[7].textContent = isoToMdy(document.getElementById('vhOilDate').value) || '\u2014';
  tds[8].textContent = tier || '\u2014';
  tds[9].textContent = isoToMdy(document.getElementById('vhRentS').value) || '\u2014';
  tds[10].textContent = isoToMdy(document.getElementById('vhRentE').value) || '\u2014';
  var pillCls = vhOpPillClass(opTxt);
  tds[11].innerHTML = '<span class="pill ' + pillCls + '"><span class="d"></span>' + opTxt + '</span>';
  vhApplyNumOpColor(tr, opTxt);
  tr.dataset.num = num.toLowerCase();
  tr.dataset.tier = tier.toLowerCase();
  tr.dataset.op = opTxt.toLowerCase();
  tr.dataset.prov = (document.getElementById('vhProv').value || '').trim().toLowerCase();
  tr.dataset.days = document.getElementById('vhDays').value || '';
  var vin = (document.getElementById('vhVin').value || '').trim();
  tr.dataset.vin = vin;
  var qrBtn = tds[0].querySelector('.vh-qr');
  if (vin) {
    if (!qrBtn) {
      qrBtn = document.createElement('button');
      qrBtn.type = 'button';
      qrBtn.className = 'vh-qr';
      qrBtn.title = 'Show VIN QR code';
      qrBtn.innerHTML = '<i class="fas fa-qrcode" aria-hidden="true"></i>';
      qrBtn.onclick = function(){ vhVinQr(qrBtn); };
      var wrap = tds[0].querySelector('.vh-numcell') || tds[0];
      wrap.appendChild(qrBtn);
    }
    qrBtn.setAttribute('data-vin', vin);
    qrBtn.setAttribute('data-num', num);
  } else if (qrBtn) {
    qrBtn.remove();
  }
}

/* maintenance history: log records (open ones editable) + the notes trail */
function vhHxDocHref(path) {
  path = (path || '').trim().replace(/\\/g, '/').replace(/^(\.\.\/)+/, '');
  if (!path) return '';
  return '../jsp/VehicleDocView.jsp?kind=file&path=' + encodeURIComponent(path);
}
function vhHxDocBtns(roHref, oilHref, regHref, otherHref) {
  var bits = [];
  function btn(label, path) {
    path = (path || '').trim();
    if (!path) return;
    var p = path.replace(/\\/g,'/').replace(/^(\.\.\/)+/, '').replace(/\\/g,'\\\\').replace(/'/g,"\\'");
    bits.push('<button type="button" class="btn2 sm" onclick="vhOpenDoc(\'file\',\'\',\'' + p + '\')">' + label + '</button>');
  }
  btn('View Registration', regHref);
  btn('View RO', roHref);
  btn('View Oil Doc', oilHref);
  btn('View Other Doc', otherHref);
  if (!bits.length) return '';
  return '<div class="vh-hxdocs" style="margin-top:6px;display:flex;gap:8px;flex-wrap:wrap;">' + bits.join('') + '</div>';
}
function vhHxPathsForRec(r) {
  var roHref = (r.roPdf || '').trim();
  var oilHref = (r.oilPdf || '').trim();
  var docHref = (r.docPdf || '').trim();
  if (!roHref && (docHref.indexOf('/RO/') >= 0 || docHref.indexOf('/ROs/') >= 0)) roHref = docHref;
  if (!oilHref && (docHref.indexOf('/OilChange/') >= 0 || docHref.indexOf('/oil change/') >= 0 || docHref.indexOf('/oil%20change/') >= 0)) oilHref = docHref;
  /* oil change rows: also treat DOC_PDF as oil if type matches */
  var ty = ((r.ty || '') + ' ' + (r.code || '')).toLowerCase();
  if (!oilHref && docHref && (ty.indexOf('oil') >= 0)) oilHref = docHref;
  var otherHref = '';
  if (docHref && docHref.indexOf('/RO/') < 0 && docHref.indexOf('/ROs/') < 0
      && docHref.indexOf('/OilChange/') < 0 && docHref.indexOf('/oil change/') < 0
      && docHref.indexOf('/oil%20change/') < 0
      && docHref.indexOf('/RegistrationForms/') < 0)
    otherHref = docHref;
  if (docHref.indexOf('/Other docs/') >= 0 || docHref.indexOf('/Other%20docs/') >= 0)
    otherHref = docHref;
  return { ro: roHref, oil: oilHref, other: otherHref };
}
function vhHxMatchRecForNote(msg) {
  msg = msg || '';
  var recs = window.VH_HX_RECS || [];
  var roM = /RO#\s*([A-Za-z0-9_-]+)/i.exec(msg);
  if (roM) {
    var want = roM[1].toLowerCase();
    for (var i = 0; i < recs.length; i++) {
      if ((recs[i].ro || '').trim().toLowerCase() === want) return recs[i];
    }
  }
  if (/MAINTENANCE\s*-\s*RO\b/i.test(msg)) {
    for (var j = 0; j < recs.length; j++) {
      var t = ((recs[j].ty || '') + ' ' + (recs[j].code || '')).toLowerCase();
      if (t.indexOf('ro') >= 0 && (recs[j].roPdf || recs[j].docPdf)) return recs[j];
    }
  }
  if (/MAINTENANCE\s*-\s*Oil/i.test(msg) || /Oil Change/i.test(msg)) {
    for (var k = 0; k < recs.length; k++) {
      var ot = ((recs[k].ty || '') + ' ' + (recs[k].code || '')).toLowerCase();
      if (ot.indexOf('oil') >= 0 && (recs[k].oilPdf || recs[k].docPdf)) return recs[k];
    }
  }
  return null;
}
function vhHist(id, name) {
  vhAjax({ requestType:'vehHistory', recordID:id }, function(resp){
    var d; try { d = JSON.parse(resp); } catch(e) { mvpxToast('Could not load history', false); return; }
    window.VH_HX_RECS = d.recs || [];
    window.VH_HX_VEHID = id;
    window.VH_HX_VEHNAME = name;
    document.getElementById('vhHxName').textContent = name;
    var regPdf = (d.regPdf || '').trim();
    /* fallback from list row */
    if (!regPdf) {
      var tr = document.querySelector('#ciRows tr[data-id="' + id + '"]');
      if (tr) regPdf = (tr.getAttribute('data-regpdf') || '').trim();
    }
    var latestRo = (d.roPdf || '').trim();
    if (!latestRo) {
      for (var di = 0; di < window.VH_HX_RECS.length; di++) {
        var rp0 = vhHxPathsForRec(window.VH_HX_RECS[di]).ro;
        if (rp0) { latestRo = rp0; break; }
      }
    }
    var latestOil = '';
    for (var oi = 0; oi < window.VH_HX_RECS.length; oi++) {
      var op0 = vhHxPathsForRec(window.VH_HX_RECS[oi]).oil;
      if (op0) { latestOil = op0; break; }
    }
    if (!latestOil) {
      var trOil = document.querySelector('#ciRows tr[data-id="' + id + '"]');
      if (trOil) latestOil = (trOil.getAttribute('data-oilpdf') || '').trim();
    }
    var latestOther = '';
    for (var xi = 0; xi < window.VH_HX_RECS.length; xi++) {
      var ot0 = vhHxPathsForRec(window.VH_HX_RECS[xi]).other;
      if (ot0) { latestOther = ot0; break; }
    }
    var h = '';
    h += '<div class="vh-step">Documents</div>';
    h += '<div class="it" style="margin-bottom:10px;">';
    var docStrip = vhHxDocBtns(latestRo, latestOil, regPdf, latestOther);
    h += docStrip || '<div class="msg" style="color:#94a3b8;">No registration / RO / oil documents on file yet.</div>';
    h += '</div>';

    h += '<div class="vh-step">Inspection photos</div>';
    var photos = d.photos || [];
    if (!photos.length) {
      h += '<div class="it"><div class="msg">No inspection photos from checkout yet.</div></div>';
    }
    photos.forEach(function(p){
      if (!/^\d+$/.test(String(p.id || ''))) return;
      var note = (p.note || '').trim();
      if (/^Returns Board: all good$/i.test(note)) note = '';
      var extra = (typeof getPageSubmitFormValues === 'function') ? getPageSubmitFormValues(true) : '';
      var href = '../servlet/MVPGServlet?submitType=9&controller=CommonUpload&recordID=' + p.id + extra;
      h += '<div class="it"><div class="top"><span>' + vhEsc(p.d || '') + '</span></div>'
         + (note ? '<div class="msg">' + vhEsc(note) + '</div>' : '')
         + '<div style="margin-top:6px"><a class="btn2 sm" target="_blank" rel="noopener" href="'
         + vhEsc(href) + '">View photo</a></div></div>';
    });

    h += '<div class="vh-step">Maintenance records (' + window.VH_HX_RECS.length + ')</div>';
    if (!window.VH_HX_RECS.length) h += '<div class="it"><div class="msg">No maintenance logged yet.</div></div>';
    window.VH_HX_RECS.forEach(function(r, i){
      var open = r.open === '1';
      var paths = vhHxPathsForRec(r);
      h += '<div class="vh-rec">'
         + '<div class="hd"><span class="ic">' + (r.ic || '&#128295;') + '</span><b>' + r.ty
         + (r.cat ? ' <span class="t" style="color:var(--da-faint)">(' + r.cat + ')</span>' : '') + '</b>'
         + '<span class="vh-openpill ' + (open ? 'open' : 'done') + '">' + (open ? 'Open' : 'Completed ' + r.done) + '</span>'
         + (open ? '<button class="btn2 sm" onclick="vhMaintEditRow(' + i + ')">Update</button>' : '')
         + '</div>'
         + '<div class="meta"><b>' + r.d + '</b>'
         + (r.shop ? ' \u00B7 ' + r.shop : '')
         + (r.ro ? ' \u00B7 RO# ' + r.ro : '')
         + (r.roDate ? ' \u00B7 RO date ' + r.roDate : '')
         + (r.parts ? ' \u00B7 Parts: ' + r.parts : '')
         + (r.nextSvc ? ' \u00B7 Next svc ' + r.nextSvc : '')
         + (r.followUp ? ' \u00B7 Follow-up ' + r.followUp + (r.asg ? ' (' + r.asg + ')' : '') : '')
         + (r.m ? '<br>' + r.m : '')
         + vhHxDocBtns(paths.ro, paths.oil, '', paths.other)
         + '</div></div>';
    });
    h += '<div class="vh-step" style="margin-top:14px">Notes &amp; status trail</div>';
    (d.notes || []).forEach(function(it){
      var match = vhHxMatchRecForNote(it.m || '');
      var paths = match ? vhHxPathsForRec(match) : { ro:'', oil:'', other:'' };
      var noteLinks = vhHxDocBtns(paths.ro, paths.oil, /registration/i.test(it.m || '') ? regPdf : '', paths.other);
      /* always offer registration link on repair-related notes when available */
      if (!noteLinks && regPdf && /repair|registration|RO#/i.test(it.m || '')) {
        noteLinks = vhHxDocBtns('', '', regPdf, '');
      }
      h += '<div class="it"><div class="top"><span>' + it.d + '</span><span>' + it.u + '</span></div>'
         + '<div class="msg">' + it.m + '</div>'
         + noteLinks
         + '</div>';
    });
    if (!(d.notes || []).length) h += '<div class="it"><div class="msg">No notes yet.</div></div>';
    document.getElementById('vhHxBody').innerHTML = h;
    document.getElementById('vhDrawer').classList.remove('on');
    document.getElementById('vhMtDrawer').classList.remove('on');
    document.getElementById('vhScrim').classList.add('on');
    document.getElementById('vhHxDrawer').classList.add('on');
  });
}
document.addEventListener('keydown', function(e){
  if (e.key === 'Escape') {
    if (document.getElementById('vhQrModal').classList.contains('on')) vhVinQrClose();
    else if (document.getElementById('vhGridPanel').classList.contains('on')) vhGridClose();
    else vhClose();
  }
});

function vhLoadQrLib(cb) {
  if (window.QRCode) { cb(); return; }
  var existing = document.querySelector('script[data-vh-qrcode]');
  if (existing) {
    existing.addEventListener('load', cb);
    return;
  }
  var s = document.createElement('script');
  s.src = 'https://cdnjs.cloudflare.com/ajax/libs/qrcodejs/1.0.0/qrcode.min.js';
  s.setAttribute('data-vh-qrcode', '1');
  s.onload = cb;
  s.onerror = function(){ mvpxToast('Could not load QR library', false); };
  document.head.appendChild(s);
}
function vhVinQr(btn) {
  var vin = (btn.getAttribute('data-vin') || '').trim();
  var num = (btn.getAttribute('data-num') || '').trim();
  if (!vin) { mvpxToast('No VIN on this vehicle', false); return; }
  document.getElementById('vhQrTitle').textContent = num ? ('VIN · ' + num) : 'VIN QR';
  document.getElementById('vhQrVin').textContent = vin;
  var box = document.getElementById('vhQrBox');
  box.innerHTML = '';
  document.getElementById('vhQrModal').classList.add('on');
  vhLoadQrLib(function(){
    box.innerHTML = '';
    new QRCode(box, {
      text: vin, width: 180, height: 180,
      colorDark: '#0f172a', colorLight: '#ffffff',
      correctLevel: QRCode.CorrectLevel.M
    });
  });
}
function vhVinQrClose() {
  document.getElementById('vhQrModal').classList.remove('on');
  document.getElementById('vhQrBox').innerHTML = '';
}

function vhRoView(btn) {
  var tr = btn.closest('tr') || btn.closest('.mvpx-card');
  var id = tr && (tr.getAttribute('data-id') || tr.getAttribute('data-for'));
  var href = (btn.getAttribute('data-href') || '').trim();
  if (btn.classList.contains('has') || href) {
    vhOpenDoc('ro', id);
    return;
  }
  var numEl = tr ? tr.querySelector('.vh-numcell a, .mono') : null;
  vhRoUpload(id, numEl ? numEl.textContent.trim() : '', btn);
}
function vhRoMarkRow(id, path) {
  if (!id || !path) return;
  var tr = document.querySelector('#ciRows tr[data-id="' + id + '"]');
  if (!tr) return;
  tr.setAttribute('data-ropdf', path);
  var btn = tr.querySelector('.vh-ro');
  if (!btn) return;
  btn.classList.remove('off');
  btn.classList.add('has');
  btn.setAttribute('data-href', '../' + path.replace(/\\/g, '/'));
  btn.title = 'View RO document';
}
function vhOilView(btn) {
  var tr = btn.closest('tr') || btn.closest('.mvpx-card');
  var id = tr && (tr.getAttribute('data-id') || tr.getAttribute('data-for'));
  var href = (btn.getAttribute('data-href') || '').trim();
  if (btn.classList.contains('has') || href) {
    vhOpenDoc('oil', id);
    return;
  }
  var numEl = tr ? tr.querySelector('.vh-numcell a, .mono') : null;
  vhOilUpload(id, numEl ? numEl.textContent.trim() : '', btn);
}
function vhOilMarkRow(id, path) {
  if (!id || !path) return;
  var tr = document.querySelector('#ciRows tr[data-id="' + id + '"]');
  if (!tr) return;
  tr.setAttribute('data-oilpdf', path);
  var btn = tr.querySelector('.vh-oil');
  if (!btn) return;
  btn.classList.remove('off');
  btn.classList.add('has');
  btn.setAttribute('data-href', '../' + path.replace(/\\/g, '/'));
  btn.title = 'View oil change document';
}

/* Registration PDF → docs/.../RegistrationForms/{Vehicle#}_{VIN}.ext */
var VH_REG_UP = { id:'', num:'', btn:null };
function vhRegIsWarn(mdy) {
  var days = (typeof VH_REG_WARN_DAYS === 'number' && VH_REG_WARN_DAYS >= 0) ? VH_REG_WARN_DAYS : 30;
  var p = (mdy || '').split('/');
  if (p.length !== 3) return false;
  var exp = new Date(parseInt(p[2],10), parseInt(p[0],10) - 1, parseInt(p[1],10));
  if (isNaN(exp.getTime())) return false;
  var lim = new Date();
  lim.setHours(0,0,0,0);
  lim.setDate(lim.getDate() + days);
  exp.setHours(0,0,0,0);
  return exp.getTime() <= lim.getTime();
}
function vhRegView(btn) {
  var tr = btn.closest('tr') || btn.closest('.mvpx-card');
  var id = tr && (tr.getAttribute('data-id') || tr.getAttribute('data-for'));
  var href = (btn.getAttribute('data-href') || '').trim();
  if (btn.classList.contains('has') || href) {
    vhOpenDoc('reg', id);
    return;
  }
  var numEl = tr ? tr.querySelector('.vh-numcell a, .mono') : null;
  vhRegUpload(id, numEl ? numEl.textContent.trim() : '', btn);
}

var VH_DOC = { kind:'', id:'', num:'', btn:null, roNum:'' };
function vhPrepFile(file, cb) {
  if (!file) { cb('', ''); return; }
  var name = file.name || 'Document.pdf';
  var lower = name.toLowerCase();
  var isImg = (file.type || '').indexOf('image/') === 0
    || /\.(png|jpe?g|gif|webp|heic|heif|jfif)$/.test(lower);
  if (!isImg) {
    var reader = new FileReader();
    reader.onload = function(){ cb(String(reader.result || ''), name); };
    reader.onerror = function(){ mvpxToast('Could not read file', false); };
    reader.readAsDataURL(file);
    return;
  }
  var url = URL.createObjectURL(file);
  var img = new Image();
  img.onload = function(){
    try {
      var max = 1600, w = img.width, h = img.height;
      if (w > max || h > max) {
        var s = Math.min(max / w, max / h);
        w = Math.round(w * s); h = Math.round(h * s);
      }
      var c = document.createElement('canvas');
      c.width = w; c.height = h;
      c.getContext('2d').drawImage(img, 0, 0, w, h);
      var dataUrl = c.toDataURL('image/jpeg', 0.82);
      URL.revokeObjectURL(url);
      cb(dataUrl, name.replace(/\.[^.]+$/, '') + '.jpg');
    } catch (ex) {
      URL.revokeObjectURL(url);
      var reader = new FileReader();
      reader.onload = function(){ cb(String(reader.result || ''), name); };
      reader.readAsDataURL(file);
    }
  };
  img.onerror = function(){
    URL.revokeObjectURL(url);
    var reader = new FileReader();
    reader.onload = function(){ cb(String(reader.result || ''), name); };
    reader.onerror = function(){ mvpxToast('Could not read file', false); };
    reader.readAsDataURL(file);
  };
  img.src = url;
}
function vhPickDoc(kind, id, num, btn) {
  VH_DOC = { kind: kind, id: id || '', num: num || '', btn: btn || null, roNum: '' };
  var f = document.getElementById('vhDocFile');
  if (!f) return;
  f.value = '';
  f.click();
}
function vhDocFileChanged() {
  var f = document.getElementById('vhDocFile');
  var file = f && f.files && f.files[0];
  if (!file) return;
  if (file.size > 50 * 1024 * 1024) {
    mvpxToast('File is too large (max 50 MB). Compress or split the file.', false); return;
  }
  if (VH_DOC.kind === 'ro') {
    var n = window.prompt('RO number', VH_DOC.roNum || '');
    if (!n || !String(n).trim()) { mvpxToast('RO number is required', false); return; }
    VH_DOC.roNum = String(n).trim();
  }
  vhPrepFile(file, function(dataUrl, name){
    if (!dataUrl) { mvpxToast('Could not read file', false); return; }
    var req = { base64: dataUrl, fileName: name, recordID: VH_DOC.id };
    if (VH_DOC.kind === 'reg') req.requestType = 'regPdfUpload';
    else if (VH_DOC.kind === 'ins') { req.requestType = 'insurancePdfUpload'; delete req.recordID; }
    else if (VH_DOC.kind === 'ro') { req.requestType = 'roPdfUpload'; req.roNum = VH_DOC.roNum; }
    else if (VH_DOC.kind === 'oil') req.requestType = 'oilPdfUpload';
    else return;
    vhAjax(req, function(resp){
      var m = /<mesg>([^<]*)<\/mesg>/.exec(resp);
      if (resp.indexOf('<status>true') < 0) {
        mvpxToast(m && m[1] ? m[1] : 'Upload failed', false);
        return;
      }
      var p = /<path>([^<]*)<\/path>/.exec(resp);
      var path = p && p[1] ? p[1] : '';
      if (VH_DOC.kind === 'reg') {
        var tr = document.querySelector('#ciRows tr[data-id="' + VH_DOC.id + '"]');
        if (tr) {
          tr.dataset.regpdf = path;
          var cell = tr.querySelector('.vh-regcell');
          if (cell) {
            if (VH_DOC.btn) VH_DOC.btn.classList.add('has');
            var view = cell.querySelector('.vh-regview');
            if (view && path) {
              view.classList.remove('off'); view.classList.add('has');
              view.setAttribute('data-href', '../' + path.replace(/\\/g, '/'));
              view.title = 'View registration form';
            }
          }
        }
      } else if (VH_DOC.kind === 'ro') vhRoMarkRow(VH_DOC.id, path);
      else if (VH_DOC.kind === 'oil') vhOilMarkRow(VH_DOC.id, path);
      else if (VH_DOC.kind === 'ins') {
        var btn = document.getElementById('vhInsBtn');
        if (btn) {
          btn.classList.add('has');
          if (path) btn.setAttribute('data-href', '../' + path.replace(/\\/g, '/'));
          btn.title = 'Auto Insurance on file — click to view';
        }
      }
      mvpxToast(m && m[1] ? m[1] : 'Uploaded', true);
      if (typeof mvpxPagerRender === 'function') mvpxPagerRender(true);
    });
  });
}
function vhRegUpload(id, num, btn) { vhPickDoc('reg', id, num, btn); }
function vhRoUpload(id, num, btn) { vhPickDoc('ro', id, num, btn); }
function vhOilUpload(id, num, btn) { vhPickDoc('oil', id, num, btn); }
function vhInsUpload() { vhPickDoc('ins', '', '', document.getElementById('vhInsBtn')); }
function vhInsView(btn) {
  var href = ((btn && btn.getAttribute('data-href')) || '').trim();
  if (!href && !(btn && btn.classList.contains('has'))) { vhInsUpload(); return; }
  vhOpenDoc('ins');
}

function vhEsc(s) {
  return String(s == null ? '' : s).replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/"/g,'&quot;');
}
function vhDocViewUrl(kind, id, path) {
  var u = '../jsp/VehicleDocView.jsp?kind=' + encodeURIComponent(kind || '');
  if (id) u += '&id=' + encodeURIComponent(id);
  if (path) u += '&path=' + encodeURIComponent(String(path).replace(/\\/g,'/').replace(/^(\.\.\/)+/, ''));
  return u + '&t=' + Date.now();
}
function vhDocModalClose() {
  var m = document.getElementById('vhDocModal');
  var body = document.getElementById('vhDocModalBody');
  if (m) m.classList.remove('on');
  if (body) body.innerHTML = '';
}
function vhOpenDoc(kind, id, path) {
  var href = vhDocViewUrl(kind, id, path);
  var title = kind === 'reg' ? 'Registration' : kind === 'ro' ? 'RO' : kind === 'oil' ? 'Oil change' : kind === 'ins' ? 'Auto Insurance' : 'Document';
  var modal = document.getElementById('vhDocModal');
  var body = document.getElementById('vhDocModalBody');
  var openA = document.getElementById('vhDocModalOpen');
  var ttl = document.getElementById('vhDocModalTitle');
  if (ttl) ttl.textContent = title;
  if (openA) openA.href = href;
  if (!modal || !body) {
    window.location.assign(href);
    return;
  }
  body.innerHTML = '';
  var fr = document.createElement('iframe');
  fr.title = title;
  fr.src = href;
  body.appendChild(fr);
  modal.classList.add('on');
}
function vhMobileCard(r) {
  var id = r.getAttribute('data-id') || '';
  var numA = r.querySelector('.vh-numcell a');
  var num = numA ? numA.textContent.trim() : (r.getAttribute('data-num') || '');
  var pill = r.querySelector('.pill');
  var st = pill ? pill.outerHTML : '';
  var vin = r.getAttribute('data-vin') || '';
  var ro = r.querySelector('.vh-ro');
  var oil = r.querySelector('.vh-oil');
  var regV = r.querySelector('.vh-regview');
  var roHas = ro && ro.classList.contains('has');
  var oilHas = oil && oil.classList.contains('has');
  var regHas = regV && regV.classList.contains('has');
  var qnum = String(num).replace(/\\/g,'\\\\').replace(/'/g,"\\'");
  function docBtn(label, has, kind, upFn) {
    var viewFn = 'vhOpenDoc(\'' + kind + '\',\'' + id + '\')';
    return '<div class="mvpx-doc">'
      + '<button type="button" class="mvpx-doc-main' + (has ? ' has' : '') + '"'
      + ' onclick="event.stopPropagation();' + (has ? viewFn : upFn) + '">' + label + '</button>'
      + '<button type="button" class="mvpx-doc-up" title="Upload ' + label + '" onclick="event.stopPropagation();' + upFn + '">↑</button>'
      + '</div>';
  }
  return '<div class="mvpx-card" data-for="' + vhEsc(id) + '" data-id="' + vhEsc(id) + '">'
    + '<div class="r1"><span class="mono">' + vhEsc(num) + '</span><span class="st">' + st + '</span></div>'
    + '<div class="r2">' + vhEsc(vin) + '</div>'
    + '<div class="mvpx-card-docs" onclick="event.stopPropagation()">'
    + docBtn('Reg', regHas, 'reg', 'vhRegUpload(\'' + id + '\',\'' + qnum + '\',this)')
    + docBtn('RO', roHas, 'ro', 'vhRoUpload(\'' + id + '\',\'' + qnum + '\',this)')
    + docBtn('Oil', oilHas, 'oil', 'vhOilUpload(\'' + id + '\',\'' + qnum + '\',this)')
    + '</div>'
    + '<div class="mvpx-card-acts" onclick="event.stopPropagation()">'
    + '<button type="button" class="btn2 sm" onclick="vhEdit(\'' + id + '\')">Edit</button>'
    + '<button type="button" class="btn2 sm" onclick="vhMaintOpen(\'' + id + '\',\'' + qnum + '\')">Maint</button>'
    + '</div></div>';
}
function vhInsClick(ev) {
  var btn = document.getElementById('vhInsBtn');
  if (btn && btn.classList.contains('has') && !(ev && ev.shiftKey)) {
    vhInsView(btn);
    return;
  }
  vhInsUpload();
}

function vhIsOpOrGrounded(opTxt) {
  var op = (opTxt || '').toLowerCase();
  return op.indexOf('oper') === 0 || op.indexOf('grounded') >= 0;
}
var VH_QR_PICK = {}; /* id -> true when selected */

function vhPrintQrCandidates() {
  var list = [];
  (VH_GRID_DATA || []).forEach(function(r){
    if (!vhIsOpOrGrounded(r.op)) return;
    var vin = (r.vin || '').trim();
    if (!vin) return;
    list.push({
      id: String(r.id || ''),
      num: r.num || '',
      vin: vin,
      op: r.op || ''
    });
  });
  list.sort(function(a, b){ return String(a.num).localeCompare(String(b.num), undefined, {numeric:true}); });
  return list;
}
function vhPrintQrVisibleIds() {
  var ids = {};
  document.querySelectorAll('#ciRows tr[data-id]').forEach(function(tr){
    if (tr.classList.contains('mvpx-flt-out')) return;
    ids[String(tr.getAttribute('data-id') || '')] = true;
  });
  return ids;
}
function vhPrintQrSelectedCount() {
  var n = 0;
  for (var k in VH_QR_PICK) if (VH_QR_PICK[k]) n++;
  return n;
}
function vhPrintQrUpdateCnt() {
  var el = document.getElementById('vhQrPickCnt');
  if (!el) return;
  var n = vhPrintQrSelectedCount();
  el.textContent = n + ' selected';
}
function vhPrintQrToggle(id, on) {
  if (on) VH_QR_PICK[id] = true;
  else delete VH_QR_PICK[id];
  vhPrintQrUpdateCnt();
}
function vhPrintQrPreset(mode) {
  var q = (document.getElementById('vhQrPickQ') || {}).value || '';
  q = String(q).trim().toLowerCase();
  var visible = mode === 'visible' ? vhPrintQrVisibleIds() : null;
  VH_QR_PICK = {};
  if (mode !== 'none') {
    vhPrintQrCandidates().forEach(function(r){
      if (q && String(r.num).toLowerCase().indexOf(q) < 0 && String(r.vin).toLowerCase().indexOf(q) < 0) return;
      if (mode === 'visible' && !visible[r.id]) return;
      VH_QR_PICK[r.id] = true;
    });
  }
  vhPrintQrRender();
}
function vhPrintQrRender() {
  var box = document.getElementById('vhQrPickList');
  if (!box) return;
  var q = (document.getElementById('vhQrPickQ') || {}).value || '';
  q = String(q).trim().toLowerCase();
  var rows = vhPrintQrCandidates().filter(function(r){
    if (!q) return true;
    return String(r.num).toLowerCase().indexOf(q) >= 0 || String(r.vin).toLowerCase().indexOf(q) >= 0;
  });
  if (!rows.length) {
    box.innerHTML = '<div class="vh-qr-pick-empty">No Operational/Grounded vehicles with a VIN match.</div>';
    vhPrintQrUpdateCnt();
    return;
  }
  var h = '';
  rows.forEach(function(r){
    var checked = VH_QR_PICK[r.id] ? ' checked' : '';
    h += '<label class="vh-qr-pick-row">'
      + '<input type="checkbox" data-id="' + String(r.id).replace(/"/g, '') + '"' + checked
      + ' onchange="vhPrintQrToggle(this.getAttribute(\'data-id\'), this.checked)">'
      + '<span><div class="nm">' + escHtml(r.num || '(no #)') + '</div>'
      + '<div class="meta">' + escHtml(r.op || '—') + ' · ' + escHtml(r.vin) + '</div></span></label>';
  });
  box.innerHTML = h;
  vhPrintQrUpdateCnt();
}
function escHtml(s) {
  return String(s == null ? '' : s)
    .replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
}
function vhPrintQrOpen() {
  var candidates = vhPrintQrCandidates();
  if (!candidates.length) {
    mvpxToast('No Operational/Grounded vehicles with a VIN', false);
    return;
  }
  VH_QR_PICK = {};
  candidates.forEach(function(r){ VH_QR_PICK[r.id] = true; });
  var q = document.getElementById('vhQrPickQ');
  if (q) q.value = '';
  vhPrintQrRender();
  document.getElementById('vhQrPrintModal').classList.add('on');
}
function vhPrintQrClose() {
  var m = document.getElementById('vhQrPrintModal');
  if (m) m.classList.remove('on');
}
function vhPrintQrBatch() {
  var list = [];
  vhPrintQrCandidates().forEach(function(r){
    if (!VH_QR_PICK[r.id]) return;
    list.push(r);
  });
  if (!list.length) {
    mvpxToast('Select at least one vehicle to print', false);
    return;
  }
  vhLoadQrLib(function(){
    var w = window.open('', '_blank');
    if (!w) { mvpxToast('Allow pop-ups to print QR codes', false); return; }
    var html = '<!DOCTYPE html><html><head><title>Vehicle VIN QR Codes</title><style>'
      + 'body{font-family:Segoe UI,Arial,sans-serif;margin:16px;color:#0f172a}'
      + 'h1{font-size:16px;margin:0 0 4px}'
      + '.meta{font-size:12px;color:#64748b;margin-bottom:14px}'
      + '.grid{display:grid;grid-template-columns:repeat(3,1fr);gap:12px}'
      + '.card{border:1px solid #cbd5e1;border-radius:8px;padding:10px;text-align:center;page-break-inside:avoid}'
      + '.card .num{font-size:15px;font-weight:800;margin-bottom:2px}'
      + '.card .op{font-size:11px;color:#64748b;margin-bottom:6px;text-transform:uppercase;letter-spacing:.04em}'
      + '.card .vin{font-size:10px;font-family:ui-monospace,Consolas,monospace;word-break:break-all;margin-top:6px;color:#334155}'
      + '.card .qr{display:inline-flex;justify-content:center}'
      + '.card .qr img,.card .qr canvas{display:block;width:120px!important;height:120px!important}'
      + '@media print{body{margin:8mm}.grid{gap:8px}@page{margin:10mm}}'
      + '</style></head><body>'
      + '<h1>Vehicle VIN QR Codes</h1>'
      + '<div class="meta">' + list.length + ' selected vehicle' + (list.length === 1 ? '' : 's')
      + ' &middot; ' + new Date().toLocaleString() + '</div>'
      + '<div class="grid" id="g"></div>'
      + '</body></html>';
    w.document.write(html);
    w.document.close();
    var g = w.document.getElementById('g');
    list.forEach(function(r, i){
      var card = w.document.createElement('div');
      card.className = 'card';
      card.innerHTML = '<div class="num"></div><div class="op"></div><div class="qr" id="q' + i + '"></div><div class="vin"></div>';
      card.querySelector('.num').textContent = r.num;
      card.querySelector('.op').textContent = r.op;
      card.querySelector('.vin').textContent = r.vin;
      g.appendChild(card);
      new QRCode(card.querySelector('.qr'), {
        text: r.vin, width: 120, height: 120,
        colorDark: '#0f172a', colorLight: '#ffffff',
        correctLevel: QRCode.CorrectLevel.M
      });
    });
    vhPrintQrClose();
    setTimeout(function(){
      try { w.focus(); w.print(); } catch (e) {}
    }, 400);
  });
}

/* ---- Excel export of currently filtered list rows ---- */
function vhCsvCell(v) {
  var s = String(v == null ? '' : v).replace(/\u2014/g, '').trim();
  if (/[",\n\r]/.test(s)) return '"' + s.replace(/"/g, '""') + '"';
  return s;
}
function vhExcelExport() {
  var headers = [
    'Vehicle Number','VIN Number','Registration Expiry','Odometer','Last Odometer Reported Date',
    'Tire Tread','Last Oil Change Mileage','Last Oil Change Date','Service Tier',
    'Rental Start','Rental End','Provider','Op Status','Out for Repair'
  ];
  var lines = [headers.map(vhCsvCell).join(',')];
  var n = 0;
  document.querySelectorAll('#ciRows tr[data-id]').forEach(function(tr){
    if (tr.classList.contains('mvpx-flt-out')) return;
    var tds = tr.querySelectorAll('td');
    if (tds.length < 13) return;
    var num = (tds[0].querySelector('a') || tds[0]).textContent.trim();
    var ofr = tr.dataset.rep === '1' ? 'Yes' : 'No';
    var prov = '';
    for (var i = 0; i < VH_GRID_DATA.length; i++) {
      if (VH_GRID_DATA[i].id === tr.getAttribute('data-id')) {
        prov = VH_GRID_DATA[i].prov || '';
        break;
      }
    }
    if (!prov) prov = tr.dataset.prov || '';
    var regTxt = (tds[2].querySelector('.vh-regdt') || tds[2]).textContent.trim();
    lines.push([
      num,
      tds[1].textContent.trim(),
      regTxt,
      tds[3].textContent.trim(),
      tds[4].textContent.trim(),
      tds[5].textContent.trim(),
      (tds[6].querySelector('.vh-oilcell span') || tds[6]).textContent.trim(),
      tds[7].textContent.trim(),
      tds[8].textContent.trim(),
      tds[9].textContent.trim(),
      tds[10].textContent.trim(),
      prov,
      (tds[11].querySelector('.pill') || tds[11]).textContent.trim(),
      ofr
    ].map(vhCsvCell).join(','));
    n++;
  });
  if (!n) { mvpxToast('No filtered vehicles to export', false); return; }
  var blob = new Blob(['\ufeff' + lines.join('\r\n')], { type:'text/csv;charset=utf-8;' });
  var a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = 'Vehicles.csv';
  document.body.appendChild(a);
  a.click();
  setTimeout(function(){ URL.revokeObjectURL(a.href); a.remove(); }, 500);
  mvpxToast('Exported ' + n + ' vehicle' + (n === 1 ? '' : 's'), true);
}

/* ---- Excel-style grid edit (odometer / oil / rental / provider / op) ---- */
function vhGridEsc(s) {
  return String(s == null ? '' : s)
    .replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/"/g,'&quot;');
}
function vhOpCodeFromText(t) {
  var want = (t || '').toLowerCase();
  for (var i = 0; i < VH_OP_OPTS.length; i++) {
    if ((VH_OP_OPTS[i].t || '').toLowerCase() === want) return VH_OP_OPTS[i].v;
  }
  return VH_OP_OPTS.length ? VH_OP_OPTS[0].v : '0';
}
function vhOpTextFromCode(v) {
  for (var i = 0; i < VH_OP_OPTS.length; i++) {
    if (String(VH_OP_OPTS[i].v) === String(v)) return VH_OP_OPTS[i].t;
  }
  return '';
}
function vhOpSelectHtml(selectedText) {
  var code = vhOpCodeFromText(selectedText);
  var h = '';
  VH_OP_OPTS.forEach(function(o){
    h += '<option value="' + vhGridEsc(o.v) + '"'
      + (String(o.v) === String(code) ? ' selected' : '') + '>'
      + vhGridEsc(o.t) + '</option>';
  });
  return h;
}
var VH_TREAD_OPTS = [
  'NEW (10/32")','GOOD (8/32")','Fair (6/32")','Replace soon (4/32")','Replace now (2/32")'
];
function vhTreadSelectHtml(selected) {
  var h = '<option value=""></option>';
  VH_TREAD_OPTS.forEach(function(t){
    h += '<option value="' + vhGridEsc(t) + '"'
      + (t === (selected || '') ? ' selected' : '') + '>'
      + vhGridEsc(t) + '</option>';
  });
  return h;
}
function vhGridOpen() {
  vhClose();
  vhGridRender();
  document.getElementById('vhGridScrim').classList.add('on');
  document.getElementById('vhGridPanel').classList.add('on');
}
function vhGridClose() {
  if (document.querySelector('#vhGridRows tr.dirty') &&
      !confirm('Discard unsaved grid changes?')) return;
  document.getElementById('vhGridPanel').classList.remove('on');
  document.getElementById('vhGridScrim').classList.remove('on');
}
function vhGridVisibleIds() {
  var ids = {};
  document.querySelectorAll('#ciRows tr[data-id]').forEach(function(tr){
    if (tr.classList.contains('mvpx-flt-out')) return;
    ids[tr.getAttribute('data-id')] = true;
  });
  return ids;
}
function vhGridRender() {
  var vis = vhGridVisibleIds();
  var h = '';
  var n = 0;
  var listId = 'vhGridProvList';
  VH_GRID_DATA.forEach(function(r){
    if (!vis[r.id]) return;
    n++;
    h += '<tr data-id="' + vhGridEsc(r.id) + '"'
      + ' data-odo="' + vhGridEsc(r.odometer) + '"'
      + ' data-ododate="' + vhGridEsc(r.odoDate) + '"'
      + ' data-tread="' + vhGridEsc(r.tireTread) + '"'
      + ' data-oilmi="' + vhGridEsc(r.oilMileage) + '"'
      + ' data-oildate="' + vhGridEsc(r.oilDate) + '"'
      + ' data-rents="' + vhGridEsc(r.rentS) + '"'
      + ' data-rente="' + vhGridEsc(r.rentE) + '"'
      + ' data-prov="' + vhGridEsc(r.prov) + '"'
      + ' data-op="' + vhGridEsc(vhOpCodeFromText(r.op)) + '">'
      + '<td class="vh-sticky vh-gnum">' + vhGridEsc(r.num) + '</td>'
      + '<td><input type="number" min="0" step="1" data-f="odometer" value="' + vhGridEsc(r.odometer) + '" oninput="vhGridDirty(this)"></td>'
      + '<td><input type="date" data-f="odoDate" value="' + mdyToIso(r.odoDate) + '" oninput="vhGridDirty(this)"></td>'
      + '<td><select data-f="tireTread" onchange="vhGridDirty(this)">' + vhTreadSelectHtml(r.tireTread) + '</select></td>'
      + '<td><input type="number" min="0" step="1" data-f="oilMileage" value="' + vhGridEsc(r.oilMileage) + '" oninput="vhGridDirty(this)"></td>'
      + '<td><input type="date" data-f="oilDate" value="' + mdyToIso(r.oilDate) + '" oninput="vhGridDirty(this)"></td>'
      + '<td><input type="date" data-f="rentS" value="' + mdyToIso(r.rentS) + '" oninput="vhGridDirty(this)"></td>'
      + '<td><input type="date" data-f="rentE" value="' + mdyToIso(r.rentE) + '" oninput="vhGridDirty(this)"></td>'
      + '<td><input list="' + listId + '" data-f="prov" value="' + vhGridEsc(r.prov) + '" oninput="vhGridDirty(this)" autocomplete="off"></td>'
      + '<td><select data-f="op" onchange="vhGridDirty(this)">' + vhOpSelectHtml(r.op) + '</select></td>'
      + '</tr>';
  });
  document.getElementById('vhGridRows').innerHTML = h ||
    '<tr><td colspan="10" style="padding:18px;color:var(--text-light,#64748b)">No vehicles match the current list filters.</td></tr>';
  document.getElementById('vhGridMeta').textContent = n + ' vehicle' + (n === 1 ? '' : 's')
    + ' (same filters as list) · Tab between cells';
  vhGridBindNav();
}
function vhGridDirty(el) {
  var tr = el.closest('tr');
  if (!tr || !tr.dataset.id) return;
  var odo = (tr.querySelector('input[data-f="odometer"]').value || '').trim();
  var odoDate = isoToMdy(tr.querySelector('input[data-f="odoDate"]').value);
  var tread = (tr.querySelector('select[data-f="tireTread"]').value || '').trim();
  var oilMi = (tr.querySelector('input[data-f="oilMileage"]').value || '').trim();
  var oilDate = isoToMdy(tr.querySelector('input[data-f="oilDate"]').value);
  var rentS = isoToMdy(tr.querySelector('input[data-f="rentS"]').value);
  var rentE = isoToMdy(tr.querySelector('input[data-f="rentE"]').value);
  var prov = (tr.querySelector('input[data-f="prov"]').value || '').trim();
  var op = tr.querySelector('select[data-f="op"]').value;
  var dirty = odo !== (tr.dataset.odo || '')
    || odoDate !== (tr.dataset.ododate || '')
    || tread !== (tr.dataset.tread || '')
    || oilMi !== (tr.dataset.oilmi || '')
    || oilDate !== (tr.dataset.oildate || '')
    || rentS !== (tr.dataset.rents || '')
    || rentE !== (tr.dataset.rente || '')
    || prov !== (tr.dataset.prov || '')
    || String(op) !== String(tr.dataset.op || '');
  tr.classList.toggle('dirty', dirty);
}
function vhGridBindNav() {
  var inputs = Array.prototype.slice.call(document.querySelectorAll('#vhGridRows input, #vhGridRows select'));
  inputs.forEach(function(inp, idx){
    inp.onkeydown = function(e){
      if (e.key === 'Enter') {
        e.preventDefault();
        var next = inputs[idx + 1];
        if (next) next.focus();
      }
    };
  });
}
function vhGridSave() {
  var dirty = document.querySelectorAll('#vhGridRows tr.dirty');
  if (!dirty.length) { mvpxToast('No changes to save', false); return; }
  var grounded = [];
  var rows = [];
  for (var i = 0; i < dirty.length; i++) {
    var tr = dirty[i];
    var odo = (tr.querySelector('input[data-f="odometer"]').value || '').trim();
    var oilMi = (tr.querySelector('input[data-f="oilMileage"]').value || '').trim();
    var op = tr.querySelector('select[data-f="op"]').value;
    if (odo && !/^\d+$/.test(odo)) {
      mvpxToast('Invalid odometer on ' + (tr.querySelector('.vh-gnum').textContent || 'row'), false);
      return;
    }
    if (oilMi && !/^\d+$/.test(oilMi)) {
      mvpxToast('Invalid oil mileage on ' + (tr.querySelector('.vh-gnum').textContent || 'row'), false);
      return;
    }
    if (String(op) === '1' && String(tr.dataset.op) !== '1')
      grounded.push((tr.querySelector('.vh-gnum').textContent || '').trim());
    rows.push({
      id: tr.dataset.id,
      odometer: odo,
      odoDate: isoToMdy(tr.querySelector('input[data-f="odoDate"]').value),
      tireTread: (tr.querySelector('select[data-f="tireTread"]').value || '').trim(),
      oilMileage: oilMi,
      oilDate: isoToMdy(tr.querySelector('input[data-f="oilDate"]').value),
      rentS: isoToMdy(tr.querySelector('input[data-f="rentS"]').value),
      rentE: isoToMdy(tr.querySelector('input[data-f="rentE"]').value),
      prov: (tr.querySelector('input[data-f="prov"]').value || '').trim(),
      op: op,
      reason: ''
    });
  }
  if (grounded.length) {
    var reason = prompt('Reason required for grounding: ' + grounded.join(', '), '');
    if (reason == null) return;
    reason = reason.trim();
    if (!reason) { mvpxToast('A reason is required when grounding', false); return; }
    rows.forEach(function(r){
      if (String(r.op) === '1') r.reason = reason;
    });
  }
  var btn = document.getElementById('vhGridSaveBtn');
  btn.disabled = true;
  vhAjax({ requestType:'vehBulkSave', rowsJson: JSON.stringify(rows) }, function(resp){
    btn.disabled = false;
    var m = /<mesg>([^<]*)<\/mesg>/.exec(resp);
    if (resp.indexOf('<status>true') >= 0) {
      rows.forEach(function(r){
        for (var i = 0; i < VH_GRID_DATA.length; i++) {
          if (VH_GRID_DATA[i].id === r.id) {
            VH_GRID_DATA[i].odometer = r.odometer;
            VH_GRID_DATA[i].odoDate = r.odoDate;
            VH_GRID_DATA[i].tireTread = r.tireTread;
            VH_GRID_DATA[i].oilMileage = r.oilMileage;
            VH_GRID_DATA[i].oilDate = r.oilDate;
            VH_GRID_DATA[i].rentS = r.rentS;
            VH_GRID_DATA[i].rentE = r.rentE;
            VH_GRID_DATA[i].prov = r.prov;
            VH_GRID_DATA[i].op = vhOpTextFromCode(r.op);
            break;
          }
        }
        vhGridApplyListRow(r);
      });
      document.getElementById('vhGridPanel').classList.remove('on');
      document.getElementById('vhGridScrim').classList.remove('on');
      mvpxToast(m && m[1] ? m[1] : 'Saved', true);
    } else {
      mvpxToast(m && m[1] ? m[1] : 'Bulk save failed', false);
    }
  });
}
function vhGridApplyListRow(r) {
  var tr = document.querySelector('#ciRows tr[data-id="' + r.id + '"]');
  if (!tr) return;
  var tds = tr.querySelectorAll('td');
  if (tds.length < 12) return;
  tds[3].textContent = r.odometer || '\u2014';
  tds[4].textContent = r.odoDate || '\u2014';
  tds[5].textContent = r.tireTread || '\u2014';
  var oilSpan = tds[6].querySelector('.vh-oilcell span') || tds[6];
  if (oilSpan && oilSpan !== tds[6]) oilSpan.textContent = r.oilMileage || '\u2014';
  else tds[6].textContent = r.oilMileage || '\u2014';
  tds[7].textContent = r.oilDate || '\u2014';
  tds[9].textContent = r.rentS || '\u2014';
  tds[10].textContent = r.rentE || '\u2014';
  var opTxt = vhOpTextFromCode(r.op) || r.op || '';
  var pillCls = vhOpPillClass(opTxt);
  tds[11].innerHTML = '<span class="pill ' + pillCls + '"><span class="d"></span>' + opTxt + '</span>';
  vhApplyNumOpColor(tr, opTxt);
  tr.dataset.op = opTxt.toLowerCase();
  tr.dataset.prov = (r.prov || '').toLowerCase();
  if (r.rentS) {
    var start = new Date(mdyToIso(r.rentS) + 'T00:00:00');
    var end = r.rentE ? new Date(mdyToIso(r.rentE) + 'T00:00:00') : new Date();
    if (!isNaN(start.getTime()) && !isNaN(end.getTime())) {
      var days = Math.round((end - start) / 86400000);
      tr.dataset.days = days < 0 ? '0' : String(days);
    }
  } else {
    tr.dataset.days = '';
  }
}

/* out-for-repair toggle: saves via ajax, flips in place (no reload) */
function vhRepair(id, btn) {
  var to = btn.classList.contains('on') ? '0' : '1';
  btn.disabled = true;
  var body = new URLSearchParams();
  body.append('submitType', '<%=SubmitType.DYNAMIC%>');
  body.append('controller', '<%=_searchBean.getController()%>');
  body.append('requestType', 'repairToggle');
  body.append('recordID', id);
  body.append('to', to);
  ['entityID','loginUser','loginUserID','loginUserRoles','loginUserDisplayName'].forEach(function(k){
    var el = document.getElementById(k); if (el) body.append(k, el.value);
  });
  fetch('../servlet/MVPGServlet', { method:'POST', headers:{'Content-Type':'application/x-www-form-urlencoded'}, body: body.toString() })
    .then(function(r){ return r.text(); })
    .then(function(resp){
      btn.disabled = false;
      var m = /<mesg>([^<]*)<\/mesg>/.exec(resp);
      if (resp.indexOf('<status>true') >= 0) {
        btn.classList.toggle('on', to === '1');
        var tr = btn.closest('tr');
        if (tr) {
          tr.dataset.rep = to;
        }
        mvpxToast(m && m[1] ? m[1] : 'Updated', true);
      } else {
        mvpxToast(m && m[1] ? m[1] : 'Update failed', false);
      }
    })
    .catch(function(){ btn.disabled = false; mvpxToast('Update failed', false); });
}
</script>

<%
/* ═══════════════ RECORD FORM VIEWS (unchanged legacy) ═══════════════ */
} else {
%>

<script>
function validatePageData(submitType, isValid) {

	if(submitType == <%=SubmitType.CREATE_CONFIRM%> || submitType == <%=SubmitType.UPDATE_CONFIRM%>) {
		if(isValid) {
			var mandatoryFieldsArray = new Array();
			mandatoryFieldsArray[mandatoryFieldsArray.length] = new Array(document.formmain["vehicleNumber"], "Vehicle Number");
			mandatoryFieldsArray[mandatoryFieldsArray.length] = new Array(document.formmain["vinNumber"], "VIN Number");
			mandatoryFieldsArray[mandatoryFieldsArray.length] = new Array(document.formmain["vehicleType"], "Vehicle Type");
			mandatoryFieldsArray[mandatoryFieldsArray.length] = new Array(document.formmain["licensePlate"], "License Plate");
			mandatoryFieldsArray[mandatoryFieldsArray.length] = new Array(document.formmain["registeredState"], "Registered State");
			mandatoryFieldsArray[mandatoryFieldsArray.length] = new Array(document.formmain["registrationExpiryDate"], "Registration Expiry");
			mandatoryFieldsArray[mandatoryFieldsArray.length] = new Array(document.formmain["serviceTier"], "Service Tier");
			mandatoryFieldsArray[mandatoryFieldsArray.length] = new Array(document.formmain["opertionalStatus"], "Opertional Status");

			if(document.formmain["opertionalStatus"].value == "0") { // Opertional
				mandatoryFieldsArray[mandatoryFieldsArray.length] = new Array(document.formmain["rentalStart"], "Rental Start");
				mandatoryFieldsArray[mandatoryFieldsArray.length] = new Array(document.formmain["rentalEnd"], "Rental End");
			}
			if(document.formmain["opertionalStatus"].value == "1") {// Grounded
				mandatoryFieldsArray[mandatoryFieldsArray.length] = new Array(document.formmain["comments"], "Reason");
			}
			isValid = validateMandatoryFieldsInForm(mandatoryFieldsArray, isValid);
		}

	} else if(submitType == <%=SubmitType.DELETE%>) {
		isValid = deleteRecord();
	}

	return isValid;
}
</script>

<%@ include file="includeHeader.jsp"%>
<div class='row my-2'>
	<div class='col-12 mb-2'>
		<div class='card'>
			<div class='card-header table-title-header m-0 py-2'>
				<div class="row">
					<div class="col-2"></div>
					<div class="col-8"><%=_recordBean.getDisplayName()%></div>
					<div class="col-2 text-right my-auto"><%if(submitType == SubmitType.BROWSE) {%><button class="btn btn-primary btn-sm" onClick="Javascript:submitPageDataForm('<%=SubmitType.CREATE%>','<%=_recordBean.getController()%>');" title="Create New">New</button><%}%></div>
				</div>
			</div>

			<%if(_errorBean != null && _errorBean.getType().length() > 0) {%>
				<div class="row text-center"><section class='alert_section'><div class='alert-box <%=_errorBean.getType()%>Color'><%=_errorBean.getMesg()%></div></section></div>
			<%}%>

			<div class='card-body m-1 p-1'>
			<%if(submitType == SubmitType.CREATE || submitType == SubmitType.UPDATE) {%>
			<script>
			function checkVehicleType(thisObj, index) {
				index = index == undefined ? "" : index;
				if(thisObj.value == "Rental") {
					enableOrDisableID("rentalStartDivID"+index, "");
					enableOrDisableID("rentalEndDivID"+index, "");
				} else {
					enableOrDisableID("rentalStartDivID"+index, "");
					enableOrDisableID("rentalEndDivID"+index, "");
				}
			}
			</script>
				<input type="hidden" id="adminVehicleID" name="adminVehicleID" value="<%=_recordBean.getAdminVehicleID()%>">
				<div class="row">
					<div class="col-12 col-md-5">
						<div class="row form-row form-group form-group-sm">
							<label class="col-12 col-md-3 col-form-label required text-left">Vehicle Number</label>
							<div class="col-12 col-md-9 text-left"><input type="text" id="vehicleNumber" name="vehicleNumber" class="form-control form-control-sm" value="<%=_recordBean.getVehicleNumber()%>"></div>
						</div>
						<div class="row form-row form-group form-group-sm">
							<label class="col-12 col-md-3 col-form-label required text-left">VIN Number</label>
							<div class="col-12 col-md-9 text-left"><input type="text" id="vinNumber" name="vinNumber" class="form-control form-control-sm" value="<%=_recordBean.getVinNumber()%>" <%if(submitType == SubmitType.UPDATE) {%>readOnly<%}%>></div>
						</div>
						<div class="row form-row form-group form-group-sm">
							<label class="col-12 col-md-3 col-form-label required text-left">Vehicle Type</label>
							<div class="col-12 col-md-9 text-left"><select id="vehicleType" name="vehicleType" class="form-control form-control-sm" onChange="checkVehicleType(this);"><option value=""></option><option value="Rental">Rental</option><option value="Amazon-Owned">Amazon-Owned</option></select></div>
						</div>
						<div class="row form-row form-group form-group-sm" id="rentalStartDivID" style="display:none">
							<label class="col-12 col-md-3 col-form-label required text-left">Rental Start</label>
							<div class="col-12 col-md-9 text-left"><input type="text" id="rentalStart" name="rentalStart" class="form-control form-control-sm datepicker" value="<%=_recordBean.getRentalStart()%>"></div>
						</div>
						<div class="row form-row form-group form-group-sm" id="rentalEndDivID" style="display:none">
							<label class="col-12 col-md-3 col-form-label required text-left">Rental End</label>
							<div class="col-12 col-md-9 text-left"><input type="text" id="rentalEnd" name="rentalEnd" class="form-control form-control-sm datepicker" value="<%=_recordBean.getRentalEnd()%>"></div>
						</div>
					</div>

					<div class="col-12 col-md-2"></div>

					<div class="col-12 col-md-5">
						<div class="row form-row form-group form-group-sm">
							<label class="col-12 col-md-3 col-form-label required text-left">License Plate</label>
							<div class="col-12 col-md-9 text-left"><input type="text" id="licensePlate" name="licensePlate" class="form-control form-control-sm" value="<%=_recordBean.getLicensePlate()%>"></div>
						</div>
						<div class="row form-row form-group form-group-sm">
							<label class="col-12 col-md-3 col-form-label required text-left">Registered State</label>
							<div class="col-12 col-md-9 text-left"><select id="registeredState" name="registeredState" class="form-control form-control-sm"><option value=""></option></select></div>
						</div>
						<div class="row form-row form-group form-group-sm">
							<label class="col-12 col-md-3 col-form-label required text-left">Registration Expiry</label>
							<div class="col-12 col-md-9 text-left"><input type="text" id="registrationExpiryDate" name="registrationExpiryDate" class="form-control form-control-sm datepicker" value="<%=_recordBean.getRegistrationExpiryDate()%>"></div>
						</div>
						<div class="row form-row form-group form-group-sm">
							<label class="col-12 col-md-3 col-form-label required text-left">Service Tier</label>
							<div class="col-12 col-md-9 text-left"><select id="serviceTier" name="serviceTier" class="form-control form-control-sm">
								<option value=""></option>
								<%_array = _mainUtil.getDataArray(_mainUtil.getServiceTier());for(int k=0; k<_array.length; k++) {%><option value="<%=_array[k][0]%>"><%=_array[k][1]%></option><%}%>
							</select></div>
						</div>
						<%if(submitType == SubmitType.UPDATE) {%>
							<div class="row form-row form-group form-group-sm">
								<label class="col-12 col-md-3 col-form-label required text-left">Opertional Status</label>
								<div class="col-12 col-md-9 text-left"><select id="opertionalStatus" name="opertionalStatus" class="form-control form-control-sm" onChange="checkOpertionalStatus(this);"><option value=""></option>
								<%_array = _mainUtil.getDataArray(_mainUtil.getOpertionalStatus());for(int k=0; k<_array.length; k++) {%><option value="<%=_array[k][0]%>"><%=_array[k][1]%></option><%}%></select></div>
							</div>
							<div class="row form-row form-group form-group-sm" id="opertionalStatusReasonDivID" <%if(!"1".equalsIgnoreCase(_recordBean.getOpertionalStatus())) {%>style="display:none"<%}%>>
								<label class="col-12 col-md-3 col-form-label required text-left">Reason</label>
								<div class="col-12 col-md-9 text-left"><textarea id="comments" name="comments" class="form-control form-control-sm"></textarea></div>
							</div>
						<%} else {%>
							<input type="hidden" id="opertionalStatus" name="opertionalStatus" value="0">
						<%}%>
					</div>
				</div>
				<script>
				function checkOpertionalStatus(thisObj) {
					enableOrDisableID("opertionalStatusReasonDivID", "none");
					if(thisObj.value == "1") {
						enableOrDisableID("opertionalStatusReasonDivID", "");
					}
				}
				initSelect2Suggestor("usStatesList", "registeredState", "<%=_recordBean.getRegisteredState()%>", false, "");
				setSelectBoxValue(document.formmain["vehicleType"], "<%=_recordBean.getVehicleType()%>");
				initSelect2SuggestorConvert("serviceTier", "", true);
				setSelect2Option("serviceTier", "<%=_recordBean.getServiceTier()%>");
				setSelectBoxValue(document.formmain["opertionalStatus"], "<%=_recordBean.getOpertionalStatus()%>");
				checkVehicleType(document.formmain["vehicleType"]);
				</script>

			<%} else if(submitType == SubmitType.BROWSE) {
				String comments = "";
				if("1".equalsIgnoreCase(_recordBean.getOpertionalStatus()) && _recordBean.getOpertionalStatusReasonList().size() > 0) {
					List tempList = (ArrayList) _recordBean.getOpertionalStatusReasonList().get(0);
					comments = tempList.get(1) == null ? "" : tempList.get(1).toString().trim();
				}%>
				<input type="hidden" id="adminVehicleID" name="adminVehicleID" value="<%=_recordBean.getAdminVehicleID()%>">
				<div class="row">
					<div class="col-12 col-md-5">
						<div class="row">
							<label class="col-5 col-md-3 col-form-label text-left">Vehicle Number</label>
							<div class="col-7 col-md-9 form-control-plaintext text-left"><%=_recordBean.getVehicleNumber()%></div>
						</div>
						<div class="row">
							<label class="col-5 col-md-3 col-form-label text-left">VIN Number</label>
							<div class="col-7 col-md-9 form-control-plaintext text-left"><%=_recordBean.getVinNumber()%></div>
						</div>
						<div class="row">
							<label class="col-5 col-md-3 col-form-label text-left">Vehicle Type</label>
							<div class="col-7 col-md-9 form-control-plaintext text-left"><%=_recordBean.getVehicleType()%></div>
						</div>
						<div class="row">
							<label class="col-5 col-md-3 col-form-label text-left">Rental Start</label>
							<div class="col-7 col-md-9 form-control-plaintext text-left"><%=_recordBean.getRentalStart()%></div>
						</div>
						<div class="row">
							<label class="col-5 col-md-3 col-form-label text-left">Rental End</label>
							<div class="col-7 col-md-9 form-control-plaintext text-left"><%=_recordBean.getRentalEnd()%></div>
						</div>
					</div>

					<div class="col-12 col-md-2"></div>

					<div class="col-12 col-md-5">
						<div class="row">
							<label class="col-5 col-md-3 col-form-label text-left">License Plate</label>
							<div class="col-7 col-md-9 form-control-plaintext text-left"><%=_recordBean.getLicensePlate()%></div>
						</div>
						<div class="row">
							<label class="col-5 col-md-3 col-form-label text-left">Registration Expiry</label>
							<div class="col-7 col-md-9 form-control-plaintext text-left"><%=_recordBean.getRegistrationExpiryDate()%></div>
						</div>
						<div class="row">
							<label class="col-5 col-md-3 col-form-label text-left">Registered State</label>
							<div class="col-7 col-md-9 form-control-plaintext text-left"><%=_recordBean.getRegisteredState()%></div>
						</div>
						<div class="row">
							<label class="col-5 col-md-3 col-form-label text-left">Service Tire</label>
							<div class="col-7 col-md-9 form-control-plaintext text-left"><%=_recordBean.getServiceTier()%></div>
						</div>
						<div class="row">
							<label class="col-5 col-md-3 col-form-label text-left">Opertional Status</label>
							<div class="col-7 col-md-9 form-control-plaintext text-left"><%=_mainUtil.getOpertionalStatus().get(_recordBean.getOpertionalStatus()) == null ? _recordBean.getOpertionalStatus() : _mainUtil.getOpertionalStatus().get(_recordBean.getOpertionalStatus())%></div>
						</div>
					</div>
				</div>

				<%if(_recordBean.getOpertionalStatusReasonList().size() > 0) {%>
				<div class="row">
					<div class="col-12 col-md-3"></div>
					<div class="col-12 col-md-6">
						<div class='card'>
							<div class='card-header table-title-header m-0 py-2'>
								<div class="row">
									<div class="col-12 col-md-2"></div>
									<div class="col-12 col-md-8">Grounded Hx</div>
									<div class="col-12 col-md-2 text-right my-auto"></div>
								</div>
							</div>

							<div class='card-body m-1 p-1'>
								<table width="100%" border="0" cellpadding="0" cellspacing="0" class="table table-bordered table-striped table-hover table-sm table-block table-vertical sortable mb-0">
									<tbody class="tbody-block">
										<%for(int i=0; i<_recordBean.getOpertionalStatusReasonList().size(); i++) {
										List tempList = (ArrayList) _recordBean.getOpertionalStatusReasonList().get(i);%>
										<tr class="tr-block">
											<td class="td-block table-value" data-th="Date" width="15%"><%=tempList.get(3) == null ? "" : tempList.get(3).toString().trim()%></td>
											<td class="td-block table-value" data-th="User" width="15%"><%=tempList.get(2) == null ? "" : tempList.get(2).toString().trim()%></td>
											<td class="td-block table-value" data-th="Reason" width="70%"><%=tempList.get(1) == null ? "" : tempList.get(1).toString().trim()%></td>
										</tr>
										<%}%>
									</tbody>
								</table>
							</div>
						</div>
					</div>
					<div class="col-12 col-md-3"></div>
				</div>
				<%}%>
			<%}%>
			</div>
		</div>

		<%if(submitType == SubmitType.CREATE || submitType == SubmitType.UPDATE) {%>
			<div class="row mt-4">
				<div class="col-4 text-left">
					<button class="btn btn-secondary text-center" onClick="Javascript:submitPageDataForm('<%=SubmitType.SEARCH%>','<%=_recordBean.getController()%>','');">Back to search</button>
				</div>
				<div class="col-4 text-center">
					<%if(submitType == SubmitType.CREATE) {%>
						<button class="btn btn-success text-center" onClick="Javascript:submitPageDataForm('<%=SubmitType.CREATE_CONFIRM%>','<%=_recordBean.getController()%>','<%=_recordBean.getAdminVehicleID()%>');">Save</button>
						<!--button class="btn btn-success text-center" onClick="Javascript:submitPageDataForm('<%=SubmitType.CREATE_CONFIRM%>','<%=_recordBean.getController()%>','<%=_recordBean.getAdminVehicleID()%>','2');">Save & Post</button --></div>
					<%} else {%>
						<button class="btn btn-success text-center" onClick="Javascript:submitPageDataForm('<%=SubmitType.UPDATE_CONFIRM%>','<%=_recordBean.getController()%>','<%=_recordBean.getAdminVehicleID()%>');">Save</button>
						<!--button class="btn btn-success text-center" onClick="Javascript:submitPageDataForm('<%=SubmitType.UPDATE_CONFIRM%>','<%=_recordBean.getController()%>','<%=_recordBean.getAdminVehicleID()%>','2');">Save & Post</button --></div>
					<%}%>
				<div class="col-4 text-right"></div>
			</div>

		<%} else if(submitType == SubmitType.BROWSE) {%>
			<div class="row mt-4">
				<div class="col-4 text-left">
					<button class="btn btn-secondary text-center" onClick="Javascript:submitPageDataForm('<%=SubmitType.SEARCH%>','<%=_recordBean.getController()%>','');">Back to search</button>
				</div>
				<div class="col-4 text-center">
				<%if("0".equalsIgnoreCase(_recordBean.getStatus())) {%>
					<button class="btn btn-primary text-center" onClick="Javascript:submitPageDataForm('<%=SubmitType.UPDATE%>','<%=_recordBean.getController()%>','<%=_recordBean.getAdminVehicleID()%>');">Edit</button>
				<%}%>
				</div>
				<div class="col-4 text-right">
				<%if("0".equalsIgnoreCase(_recordBean.getStatus())) {%>
					<button class="btn btn-danger text-center" onClick="Javascript:submitPageDataForm('<%=SubmitType.DELETE%>','<%=_recordBean.getController()%>','<%=_recordBean.getAdminVehicleID()%>');">Delete</button>
				<%}%>
				</div>
			</div>
		<%}%>
	</div>
</div>
<%@ include file="includeFooter.jsp"%>
<%}%>