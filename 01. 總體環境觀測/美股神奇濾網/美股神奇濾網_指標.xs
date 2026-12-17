{@type:indicator}
// ============================================================
// 腳本名稱：老墨的美股神奇濾網（指標）
// 邏輯說明：兩檔 ETF 相除得到「比值」，看資金偏攻擊還是偏防守。
//           判斷方式一：比值站上 N 日均線（加緩衝）＝綠燈，跌破＝紅燈
//           判斷方式二：比值比 N 天前高（加緩衝）＝綠燈，比 N 天前低＝紅燈
//           緩衝區內維持原本燈號，避免在線附近一直換邊
// 預設設定：XLY ÷ XLP、站上均線、200 天、緩衝 2%
// 使用方式：分子分母已在程式裡指定，主商品不用是 SPY，掛在任何一檔美股的日線圖都可以
//           （建議用美股，日期與交易日才會跟 XLY、XLP 對齊）；所有參數都是下拉式選單
// 注意：本指標只把比值與燈號畫出來，是觀察工具，不是買賣訊號。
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
        ["緩衝：5%", 5]), quickedit:=true);

var:
    _numpx(0),       // 分子收盤價（還原）
    _denpx(0),       // 分母收盤價（還原）
    _ratio(0),       // 比值＝分子 ÷ 分母
    _base(0),        // 比較基準：均線，或 N 天前的比值
    _upper(0),       // 轉綠燈門檻＝基準 ×（1＋緩衝）
    _lower(0),       // 轉紅燈門檻＝基準 ×（1－緩衝）
    _state(0);       // 目前燈號：1＝綠燈、-1＝紅燈、0＝還沒判斷

// ------------------------------
// 2. 邏輯判斷區
// ------------------------------

// (1) 抓兩檔的收盤價（用還原價，含配息）
_numpx = getsymbolfield(_numsym, "收盤價", "D", adjusted:=true, default:=0);
_denpx = getsymbolfield(_densym, "收盤價", "D", adjusted:=true, default:=0);

// (2) 相除得到比值
if _denpx > 0 and _numpx > 0 then
    _ratio = _numpx / _denpx
else
    _ratio = _ratio[1];

// (3) 算比較基準與上下門檻
if _mode = 1 then
    _base = average(_ratio, _length)
else
    _base = _ratio[_length];

_upper = _base * (1 + _bufpct / 100);
_lower = _base * (1 - _bufpct / 100);

// (4) 越過門檻才換燈號，緩衝區裡維持原狀
condition1 = currentbar > _length and _ratio > _upper;   // 明顯站上
condition2 = currentbar > _length and _ratio < _lower;   // 明顯跌破

if condition1 then _state = 1;
if condition2 then _state = -1;

// ------------------------------
// 3. 腳本輸出區
// ------------------------------
plot1(_ratio, "比值");

if currentbar > _length then begin
    plot2(_base, "比較基準");
    plotfill(3, _lower, _upper, "緩衝區");
end
else begin
    noplot(2);
    noplot(3);
end;

// 燈號換邊的那一天才打點（綠燈點、紅燈點請在前台設顏色）
if _state = 1 and _state[1] <> 1 then
    plot4(_ratio, "轉綠燈")
else
    noplot(4);

if _state = -1 and _state[1] <> -1 then
    plot5(_ratio, "轉紅燈")
else
    noplot(5);
