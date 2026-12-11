{@type:sensor}
// ============================================================
// 腳本名稱：ORB 區間突破警示（訊號重置版）
// 邏輯說明：跟 ORB 區間突破指標同一套邏輯。區間結束後，收盤突破高點／
//           跌破低點、假突破／假跌破拉回中線、到達滿足點時發出警示。
//           假突破／假跌破觸發後關閉偵測，直到下一次突破／跌破才重新啟動。
// 適用市場：台股、台指期（日盤、夜盤、全日盤；夜盤預設 15:00 起算，可改美股開盤）、
//           美股（自動換夏令冬令），或自訂時間
// 使用方式：策略雷達「觸發設定」選「K棒內單次觸發」，頻率跟看盤用的分 K 一致。
// ============================================================

// ------------------------------
// 1. 變數宣告區
// ------------------------------
input:
    _session(1, "市場時段", inputkind:=dict(
        ["市場時段：自動判斷（看商品）", 1],
        ["市場時段：台股 09:00", 2],
        ["市場時段：台指期日盤 08:45", 3],
        ["市場時段：台指期夜盤", 4],
        ["市場時段：台指期全日盤", 5],
        ["市場時段：美股（自動換夏令冬令）", 6],
        ["市場時段：自訂時間", 7]
    )),
    _orbmin(30, "開盤區間", inputkind:=dict(
        ["開盤區間：5分鐘", 5],
        ["開盤區間：10分鐘", 10],
        ["開盤區間：15分鐘", 15],
        ["開盤區間：20分鐘", 20],
        ["開盤區間：30分鐘", 30],
        ["開盤區間：45分鐘", 45],
        ["開盤區間：60分鐘", 60]
    )),
    _nightstart(2, "台指期夜盤起點", inputkind:=dict(
        ["夜盤起點：15:00 夜盤開盤", 2],
        ["夜盤起點：美股開盤", 1]
    )),
    _customstart(090000, "自訂：區間起始時間"),
    _customend(133000, "自訂：訊號截止時間"),
    _targetmultstr("0.5", "滿足點倍數", inputkind:=dict(
        ["滿足點倍數：0.5倍", "0.5"],
        ["滿足點倍數：1.0倍", "1.0"],
        ["滿足點倍數：1.5倍", "1.5"],
        ["滿足點倍數：2.0倍", "2.0"],
        ["滿足點倍數：2.5倍", "2.5"],
        ["滿足點倍數：3.0倍", "3.0"]
    )),
    _alertset(1, "通知內容", inputkind:=dict(
        ["通知內容：全部訊號", 1],
        ["通知內容：只要突破跌破", 2],
        ["通知內容：只要假突破假跌破", 3],
        ["通知內容：只要到達滿足點", 4]
    )),
    _confirm(1, "觸發時機", inputkind:=dict(
        ["觸發時機：盤中即時", 1],
        ["觸發時機：K棒收盤確認", 2]
    )),
    _totalbars(600, "資料讀取筆數");                // 1 分 K 用 600 筆，所有內建時段都夠

var:
    _targetmult(0),         // 滿足點倍數（數值）
    _preset(0),             // 實際使用的時段（自動判斷之後）
    _tm(0),                 // 這根 K 棒收完的時間，換算成一天的第幾分鐘
    _mon(0),                // 月份
    _lastsun(0),            // 這個月最近一個星期日是幾號
    _usdst(false),          // 美國是否為夏令時間
    _usopen(0),             // 美股開盤（台灣時間，第幾分鐘）
    _nightanchor(0),        // 台指期夜盤區間起點（第幾分鐘）
    _anchor1(0),            // 起點一：區間開始的時間（第幾分鐘）
    _sigend1(0),            // 起點一：訊號截止的時間
    _anchor2(0),            // 起點二：只有「台指期全日盤」用到
    _sigend2(0),            // 起點二：訊號截止的時間
    _el1(0),                // 距離起點一過了幾分鐘
    _el2(0),                // 距離起點二過了幾分鐘
    _dur1(0),               // 起點一到訊號截止共幾分鐘
    _dur2(0),               // 起點二到訊號截止共幾分鐘
    _el(0),                 // 距離最近一個起點過了幾分鐘
    _sigdur(0),             // 最近一個起點到訊號截止共幾分鐘
    _inrange(false),        // 這根是否在計算區間內
    _isfirstbar(false),     // 這根是否為區間的第一根
    _insigwin(false),       // 這根是否在訊號有效時段
    _rangehigh(0),          // 區間最高價
    _rangelow(0),           // 區間最低價
    _midrange(0),           // 區間中點
    _amplitude(0),          // 區間振幅
    _targethigh(0),         // 多方滿足點
    _targetlow(0),          // 空方滿足點
    _hasbrokenup(false),    // 已突破高點，等待假突破偵測
    _hasbrokendown(false),  // 已跌破低點，等待假跌破偵測
    _sidehigh(0),           // 收盤在區間高點哪一邊：1 上方、-1 下方、0 還沒分出來
    _sidelow(0),            // 收盤在區間低點哪一邊
    _sidemid(0),            // 收盤在中線哪一邊
    _sidetgth(0),           // 收盤在多方滿足點哪一邊
    _sidetgtl(0),           // 收盤在空方滿足點哪一邊
    _xhigh(false),          // 收盤穿越區間高點
    _xlow(false),           // 收盤跌破區間低點
    _xmiddn(false),         // 收盤跌破中線
    _xmidup(false),         // 收盤站上中線
    _xtgtup(false),         // 收盤穿越多方滿足點
    _xtgtdn(false),         // 收盤跌破空方滿足點
    _evtup(false),          // 事件：突破高點
    _evtdown(false),        // 事件：跌破低點
    _evtfailup(false),      // 事件：假突破拉回
    _evtfaildown(false),    // 事件：假跌破拉回
    _evttgtup(false),       // 事件：到達多方滿足點
    _evttgtdn(false),       // 事件：到達空方滿足點
    _k(0),                  // 看第幾根：0 = 這根（即時），1 = 上一根（收盤確認）
    _valid(false),          // 收盤確認模式下，上一根必須是同一段時段
    _msg("");               // 警示訊息

// ------------------------------
// 2. 邏輯判斷區
// ------------------------------

// 2-1 資料量、頻率與參數檢查
settotalbar(_totalbars);

if barfreq <> "Min" then
    raiseruntimeerror("ORB 警示只支援分鐘線");
if mod(_orbmin, barinterval) <> 0 then
    raiseruntimeerror("開盤區間 " + numtostr(_orbmin, 0) + " 分鐘不是 K 棒週期的整數倍，請換區間或頻率");

_targetmult = strtonum(_targetmultstr);

// 2-2 決定市場時段：自動判斷就看商品屬於哪個交易所
_preset = _session;
if _session = 1 then begin
    if symbolexchange = "US" then _preset = 6
    else if symbolexchange = "TF" then _preset = 5
    else if symbolexchange = "TW" then _preset = 2
    else _preset = 7;
end;

// 美國夏令時間：3 月第二個星期日 ～ 11 月第一個星期日
// XQ 的美股 K 棒用台灣時間，美股開盤夏令是 21:30、冬令是 22:30
_mon = month(date);
_lastsun = dayofmonth(date) - dayofweek(date);
_usdst = (_mon > 3 and _mon < 11) or (_mon = 3 and _lastsun >= 8) or (_mon = 11 and _lastsun <= 0);
_usopen = iff(_usdst, 1290, 1350);
_nightanchor = iff(_nightstart = 1, _usopen, 900);   // 15:00，或美股開盤

// 各時段的「區間起點」與「訊號截止」（一天的第幾分鐘）
if _preset = 2 then begin
    _anchor1 = 540;                   // 台股 09:00
    _sigend1 = 810;                   // 到 13:30
end
else if _preset = 3 or _preset = 5 then begin
    _anchor1 = 525;                   // 台指期日盤 08:45
    _sigend1 = 825;                   // 到 13:45
end
else if _preset = 4 then begin
    _anchor1 = _nightanchor;          // 台指期夜盤：15:00 或美股開盤
    _sigend1 = 300;                   // 到 05:00
end
else if _preset = 6 then begin
    _anchor1 = _usopen;               // 美股開盤
    _sigend1 = _usopen + 390;         // 到收盤（6.5 小時）
end
else begin
    _anchor1 = intportion(_customstart / 10000) * 60 + mod(intportion(_customstart / 100), 100);
    _sigend1 = intportion(_customend / 10000) * 60 + mod(intportion(_customend / 100), 100);
end;

// 第二個起點：只有「台指期全日盤」用到，其他時段跟第一個一樣
_anchor2 = _anchor1;
_sigend2 = _sigend1;
if _preset = 5 then begin
    _anchor2 = _nightanchor;
    _sigend2 = 300;
end;

// 2-3 這根收完時，距離起點過了幾分鐘（XQ 分 K 的時間標的是 K 棒結束時間）
_tm = intportion(time / 10000) * 60 + mod(intportion(time / 100), 100);
_el1 = _tm - _anchor1;
if _el1 <= 0 then _el1 = _el1 + 1440;
_el2 = _tm - _anchor2;
if _el2 <= 0 then _el2 = _el2 + 1440;
_dur1 = _sigend1 - _anchor1;
if _dur1 <= 0 then _dur1 = _dur1 + 1440;
_dur2 = _sigend2 - _anchor2;
if _dur2 <= 0 then _dur2 = _dur2 + 1440;

if _el2 < _el1 then begin
    _el = _el2;
    _sigdur = _dur2;
end
else begin
    _el = _el1;
    _sigdur = _dur1;
end;

_inrange = _el <= _orbmin;
_insigwin = _el > _orbmin and _el <= _sigdur;

// 2-4 區間計算：進入區間的第一根就重置
_isfirstbar = _inrange and (_inrange[1] = false or _el <= _el[1]);

if _isfirstbar then begin
    _rangehigh = high;
    _rangelow = low;
    _hasbrokenup = false;
    _hasbrokendown = false;
    _sidehigh = 0;
    _sidelow = 0;
    _sidemid = 0;
    _sidetgth = 0;
    _sidetgtl = 0;
end
else if _inrange then begin
    _rangehigh = maxlist(_rangehigh, high);
    _rangelow = minlist(_rangelow, low);
end;

if _rangehigh > 0 then begin
    _amplitude = _rangehigh - _rangelow;
    _midrange = (_rangehigh + _rangelow) / 2;
    _targethigh = _rangehigh + _amplitude * _targetmult;
    _targetlow = _rangelow - _amplitude * _targetmult;
end;

// 2-5 穿越判斷（每根都算）
// 不用 cross over：XQ 的 cross over 遇到「收盤剛好等於線」只往回找 6 根，
// 價格黏在線上超過 6 根才突破就抓不到。改記「收盤在線的哪一邊」，相等沿用上一次
if close > _rangehigh then _sidehigh = 1 else if close < _rangehigh then _sidehigh = -1;
if close > _rangelow then _sidelow = 1 else if close < _rangelow then _sidelow = -1;
if close > _midrange then _sidemid = 1 else if close < _midrange then _sidemid = -1;
if close > _targethigh then _sidetgth = 1 else if close < _targethigh then _sidetgth = -1;
if close > _targetlow then _sidetgtl = 1 else if close < _targetlow then _sidetgtl = -1;

_xhigh = _sidehigh = 1 and _sidehigh[1] <> 1;
_xlow = _sidelow = -1 and _sidelow[1] <> -1;
_xmiddn = _sidemid = -1 and _sidemid[1] <> -1;
_xmidup = _sidemid = 1 and _sidemid[1] <> 1;
_xtgtup = _sidetgth = 1 and _sidetgth[1] <> 1;
_xtgtdn = _sidetgtl = -1 and _sidetgtl[1] <> -1;

// 2-6 訊號狀態機（先判斷假突破／假跌破，再判斷新的突破／跌破）
_evtup = false;
_evtdown = false;
_evtfailup = false;
_evtfaildown = false;
_evttgtup = false;
_evttgtdn = false;

if _inrange = false and _rangehigh > 0 and _insigwin then begin
    if _hasbrokenup and _xmiddn then begin
        _evtfailup = true;
        _hasbrokenup = false;
    end;
    if _hasbrokendown and _xmidup then begin
        _evtfaildown = true;
        _hasbrokendown = false;
    end;
    if _xhigh then begin
        _evtup = true;
        _hasbrokenup = true;
        _hasbrokendown = false;
    end;
    if _xlow then begin
        _evtdown = true;
        _hasbrokendown = true;
        _hasbrokenup = false;
    end;
    _evttgtup = _xtgtup;
    _evttgtdn = _xtgtdn;
end;

// 2-7 觸發時機：盤中即時看這一根；收盤確認看上一根（已經收完的那根），
//     而且上一根要跟這一根在同一段時段（不拿昨天最後一根來叫）
_k = iff(_confirm = 1, 0, 1);
_valid = (_k = 0) or (_el > _el[1]);

// 2-8 組訊息（同一根多個事件會串在一起）
_msg = "";
if _valid and (_alertset = 1 or _alertset = 3) then begin
    if _evtfailup[_k] then _msg = _msg + "[假突破拉回中線]";
    if _evtfaildown[_k] then _msg = _msg + "[假跌破拉回中線]";
end;
if _valid and (_alertset = 1 or _alertset = 2) then begin
    if _evtup[_k] then _msg = _msg + "[突破區間高點]";
    if _evtdown[_k] then _msg = _msg + "[跌破區間低點]";
end;
if _valid and (_alertset = 1 or _alertset = 4) then begin
    if _evttgtup[_k] then _msg = _msg + "[到達多方滿足點]";
    if _evttgtdn[_k] then _msg = _msg + "[到達空方滿足點]";
end;

// ------------------------------
// 3. 腳本輸出區
// ------------------------------
if _msg <> "" then begin
    ret = 1;
    retmsg = "ORB " + _msg
        + " 價格 " + numtostr(close[_k], 2)
        + " / 區間 " + numtostr(_rangelow, 2) + "-" + numtostr(_rangehigh, 2)
        + " / 中線 " + numtostr(_midrange, 2);
end;
