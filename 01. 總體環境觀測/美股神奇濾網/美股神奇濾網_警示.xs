{@type:sensor}
// ============================================================
// 腳本名稱：老墨的美股神奇濾網（警示）
// 邏輯說明：跟「老墨的美股神奇濾網（指標）」同一套規則。
//           兩檔 ETF 相除得到比值，越過「基準 ±緩衝」才換燈號；
//           燈號一換（綠轉紅、紅轉綠）就跳警示。
// 預設設定：XLY ÷ XLP、站上均線、200 天、緩衝 2%、收盤確認
// 使用方式：分子分母已在程式裡指定，警示商品不用是 SPY，任選一檔美股、頻率用日線即可
//           （建議用美股，日期與交易日才會跟 XLY、XLP 對齊）；所有參數都是下拉式選單
//   觸發時機「收盤確認」：昨天收盤換燈，今天第一筆成交就提醒
//   觸發時機「盤中即時」：盤中一越過門檻就提醒，收盤前可能又變回來
// 注意：警示只是燈號變化的通知，是觀察工具，不是買賣訊號。
// ============================================================
// 此代碼參考資料感謝 XQ 達人園長、院長、貓老大、老墨和馬克提供
// ============================================================

// ------------------------------
// 1. 變數宣告區
// ------------------------------
input:
    _numsym("XLY.US", "分子", inputkind:=dict(
        ["分子：XLY 非必需消費", "XLY.US"],
        ["分子：XLK 科技", "XLK.US"],
        ["分子：XLI 工業", "XLI.US"],
        ["分子：SMH 半導體", "SMH.US"],
        ["分子：EEM 新興市場", "EEM.US"]), quickedit:=true),
    _densym("XLP.US", "分母", inputkind:=dict(
        ["分母：XLP 必需消費", "XLP.US"],
        ["分母：XLU 公用事業", "XLU.US"],
        ["分母：SPY 大盤", "SPY.US"]), quickedit:=true),
    _mode(1, "判斷方式", inputkind:=dict(
        ["判斷方式：站上均線", 1],
        ["判斷方式：比 N 天前高", 2]), quickedit:=true),
    _length(200, "天數", inputkind:=dict(
        ["天數：60", 60],
        ["天數：100", 100],
        ["天數：150", 150],
        ["天數：200", 200],
        ["天數：250", 250],
        ["天數：300", 300]), quickedit:=true),
    _bufpct(2, "緩衝", inputkind:=dict(
        ["緩衝：0%", 0],
        ["緩衝：1%", 1],
        ["緩衝：2%", 2],
        ["緩衝：3%", 3],
        ["緩衝：5%", 5]), quickedit:=true),
    _trigger(1, "觸發時機", inputkind:=dict(
        ["觸發時機：收盤確認", 1],
        ["觸發時機：盤中即時", 2]), quickedit:=true),
    _notify(1, "通知方式", inputkind:=dict(
        ["通知方式：只在換燈時", 1],
        ["通知方式：每天回報燈號", 2]), quickedit:=true);

// 警示預設只讀 200 根 K；300 天均線加上燈號暖身，需要更多 K 棒
settotalbar(600);

var:
    _numpx(0),       // 分子收盤價（還原）
    _denpx(0),       // 分母收盤價（還原）
    _ratio(0),       // 比值＝分子 ÷ 分母
    _base(0),        // 比較基準：均線，或 N 天前的比值
    _upper(0),       // 轉綠燈門檻
    _lower(0),       // 轉紅燈門檻
    _state(0),       // 目前燈號：1＝綠燈、-1＝紅燈、0＝還沒判斷
    _now(0),         // 拿來判斷的燈號（收盤確認＝昨天的、盤中即時＝今天的）
    _prev(0),        // 再前一根的燈號
    _dist(0),        // 比值離基準幾 %
    _pair(""),       // 比值名稱，例如 XLY.US/XLP.US
    _light(""),      // 燈號文字
    _msg("");        // 組好的警示訊息

// ------------------------------
// 2. 邏輯判斷區
// ------------------------------

// (1) 抓兩檔的收盤價（還原價），相除得到比值
_numpx = getsymbolfield(_numsym, "收盤價", "D", adjusted:=true, default:=0);
_denpx = getsymbolfield(_densym, "收盤價", "D", adjusted:=true, default:=0);

if _denpx > 0 and _numpx > 0 then
    _ratio = _numpx / _denpx
else
    _ratio = _ratio[1];

// (2) 比較基準與上下門檻
if _mode = 1 then
    _base = average(_ratio, _length)
else
    _base = _ratio[_length];

_upper = _base * (1 + _bufpct / 100);
_lower = _base * (1 - _bufpct / 100);

// (3) 越過門檻才換燈號，緩衝區裡維持原狀
condition1 = currentbar > _length and _ratio > _upper;
condition2 = currentbar > _length and _ratio < _lower;

if condition1 then _state = 1;
if condition2 then _state = -1;

// (4) 依觸發時機，決定拿哪一根的燈號來比
if _trigger = 1 then begin
    _now = _state[1];
    _prev = _state[2];
end
else begin
    _now = _state;
    _prev = _state[1];
end;

// (5) 組訊息用的文字
_pair = _numsym + "/" + _densym;
if _base > 0 then _dist = (_ratio / _base - 1) * 100 else _dist = 0;
if _now = 1 then _light = "綠燈" else if _now = -1 then _light = "紅燈" else _light = "尚未判斷";

condition3 = _now <> 0 and _prev <> 0 and _now <> _prev;   // 燈號換邊

// ------------------------------
// 3. 腳本輸出區
// ------------------------------
if _notify = 1 then begin
    if condition3 then begin
        if _trigger = 1 then
            _msg = "美股紅綠燈 昨日收盤轉" + _light + " " + _pair
        else
            _msg = "美股紅綠燈 盤中轉" + _light + "（收盤前可能變回）" + _pair;
        ret = 1;
        retmsg = _msg;
    end;
end
else begin
    _msg = "美股紅綠燈 " + _light + " " + _pair + " " + numtostr(_ratio, 3)
        + " 距基準 " + numtostr(_dist, 2) + "%";
    if condition3 then _msg = "換燈！" + _msg;
    ret = 1;
    retmsg = _msg;
end;
