//+------------------------------------------------------------------+
//|                                                      stk_BBW.mq4 |
//|                                                     MTF light ver |
//|                                                              stk |
//+------------------------------------------------------------------+
#property copyright "stk"
#property link      "https://stk.com"
#property version   "1.01"
#property description "stk_BBW with Multi-Timeframe (MTF) Functionality - lightweight version"

#property indicator_separate_window
#property indicator_buffers 5

#property indicator_color1 clrRoyalBlue
#property indicator_width1 2
#property indicator_width2 2
#property indicator_width3 2

#property indicator_level1 0.0015
#property indicator_level2 0.0005

#property strict

//---- input parameters
extern ENUM_TIMEFRAMES TimeFrame    = PERIOD_H1;
extern int             BBPeriod     = 20;          // 期間
extern int             StdDeviation = 2;
extern color           Up_color     = clrAqua;     // 上昇_color
extern color           Dn_color     = clrMagenta;  // 下降_color
extern double          Up_point     = 0.0003;      // 上昇_point
extern double          Dn_point     = 0.0003;      // 下降_point

// ---- 色分けのための2つの判定数値設定 ----
extern double          Level_A      = 0.0015;      // ラインA (これ以上でColor_Above_Aの色)
extern double          Level_B      = 0.0005;      // ラインB (これ以下でColor_Below_Bの色)

// ---- 背景ゾーンの色設定 ----
extern color           Color_Above_A = clrMistyRose;    // ラインA以上の背景色（淡い赤）
extern color           Color_Middle  = clrLightYellow;  // ラインAとラインBの間の背景色（淡い黄）
extern color           Color_Below_B = clrLightCyan;    // ラインB以下の背景色（淡い青）

//---- buffers
double BLGBuffer[];
double BBWUp[];
double BBWDn[];
double BBWUp_s[];
double BBWDn_s[];

// オブジェクト識別用の共通プレフィックス
string ObjPrefix = "BBW_L_MTF_BG_";

bool     LastBgInitialized = false;
datetime LastBgBarTime = 0;
int      LastBgWindow = -1;
int      LastBgFirstVisible = -1;
int      LastBgBarsPerChart = -1;
double   LastBgMax = 0.0;
double   LastBgMin = 0.0;
double   LastBgLevelA = 0.0;
double   LastBgLevelB = 0.0;
color    LastBgColorAboveA = clrBlack;
color    LastBgColorMiddle = clrBlack;
color    LastBgColorBelowB = clrBlack;

//+------------------------------------------------------------------+
//| 時間足の数値をわかりやすい文字列に変換する補助関数                |
//+------------------------------------------------------------------+
string GetTFString(ENUM_TIMEFRAMES tf)
  {
   if(tf == PERIOD_CURRENT)
      tf = (ENUM_TIMEFRAMES)Period();
   if(tf == PERIOD_M1)
      return("M1");
   if(tf == PERIOD_M5)
      return("M5");
   if(tf == PERIOD_M15)
      return("M15");
   if(tf == PERIOD_M30)
      return("M30");
   if(tf == PERIOD_H1)
      return("H1");
   if(tf == PERIOD_H4)
      return("H4");
   if(tf == PERIOD_D1)
      return("D1");
   if(tf == PERIOD_W1)
      return("W1");
   if(tf == PERIOD_MN1)
      return("MN1");
   return("H1");
  }

//+------------------------------------------------------------------+
//| 表示に使う時間足を確定する                                       |
//+------------------------------------------------------------------+
ENUM_TIMEFRAMES EffectiveTimeFrame()
  {
   ENUM_TIMEFRAMES tf = TimeFrame;
   if(tf == PERIOD_CURRENT)
      tf = (ENUM_TIMEFRAMES)Period();
   if((int)tf < Period())
      tf = (ENUM_TIMEFRAMES)Period();
   return(tf);
  }

//+------------------------------------------------------------------+
//| 時間足を秒数へ変換する                                           |
//+------------------------------------------------------------------+
int TFSeconds(ENUM_TIMEFRAMES tf)
  {
   if(tf == PERIOD_CURRENT)
      tf = (ENUM_TIMEFRAMES)Period();
   return((int)tf * 60);
  }

//+------------------------------------------------------------------+
//| インジケータ名                                                   |
//+------------------------------------------------------------------+
string IndicatorName(ENUM_TIMEFRAMES tf)
  {
   return("Bandswidth-L-MTF-" + GetTFString(tf) + "(" +
          IntegerToString(BBPeriod) + "," + IntegerToString(StdDeviation) + ")");
  }

//+------------------------------------------------------------------+
//| BBW値を計算する                                                  |
//+------------------------------------------------------------------+
double CalculateBBW(ENUM_TIMEFRAMES tf, int shift)
  {
   if(shift < 0)
      return(EMPTY_VALUE);

   double middle = iBands(NULL, tf, BBPeriod, StdDeviation, 0, PRICE_CLOSE, MODE_MAIN, shift);
   if(middle == 0.0)
      return(EMPTY_VALUE);

   double upper = iBands(NULL, tf, BBPeriod, StdDeviation, 0, PRICE_CLOSE, MODE_UPPER, shift);
   double lower = iBands(NULL, tf, BBPeriod, StdDeviation, 0, PRICE_CLOSE, MODE_LOWER, shift);
   return((upper - lower) / middle);
  }

//+------------------------------------------------------------------+
//| 同じ上位足インデックスのBBW値を再利用する                         |
//+------------------------------------------------------------------+
double CachedBBW(ENUM_TIMEFRAMES tf, int shift, int &cached_shift, double &cached_value)
  {
   if(shift < 0)
      return(EMPTY_VALUE);

   if(shift != cached_shift)
     {
      cached_value = CalculateBBW(tf, shift);
      cached_shift = shift;
     }

   return(cached_value);
  }

//+------------------------------------------------------------------+
//| バッファを空にする                                               |
//+------------------------------------------------------------------+
void ClearPlotBuffers(int i)
  {
   BBWUp[i] = EMPTY_VALUE;
   BBWDn[i] = EMPTY_VALUE;
   BBWUp_s[i] = EMPTY_VALUE;
   BBWDn_s[i] = EMPTY_VALUE;
  }

//+------------------------------------------------------------------+
//| 背景更新が必要か判定する                                         |
//+------------------------------------------------------------------+
bool BackgroundNeedsUpdate(int window_idx, double win_max, double win_min)
  {
   int first_visible = WindowFirstVisibleBar();
   int bars_per_chart = WindowBarsPerChart();

   if(!LastBgInitialized ||
      LastBgBarTime != Time[0] ||
      LastBgWindow != window_idx ||
      LastBgFirstVisible != first_visible ||
      LastBgBarsPerChart != bars_per_chart ||
      LastBgMax != win_max ||
      LastBgMin != win_min ||
      LastBgLevelA != Level_A ||
      LastBgLevelB != Level_B ||
      LastBgColorAboveA != Color_Above_A ||
      LastBgColorMiddle != Color_Middle ||
      LastBgColorBelowB != Color_Below_B)
     {
      LastBgInitialized = true;
      LastBgBarTime = Time[0];
      LastBgWindow = window_idx;
      LastBgFirstVisible = first_visible;
      LastBgBarsPerChart = bars_per_chart;
      LastBgMax = win_max;
      LastBgMin = win_min;
      LastBgLevelA = Level_A;
      LastBgLevelB = Level_B;
      LastBgColorAboveA = Color_Above_A;
      LastBgColorMiddle = Color_Middle;
      LastBgColorBelowB = Color_Below_B;
      return(true);
     }

   return(false);
  }

//+------------------------------------------------------------------+
//| 背景ゾーンオブジェクトを作成・更新する補助関数                    |
//+------------------------------------------------------------------+
void UpdateBackgroundZone(string name, datetime t1, double v1, datetime t2, double v2, color clr, int win)
  {
   string obj_name = ObjPrefix + name;

   if(ObjectFind(0, obj_name) < 0)
     {
      ObjectCreate(0, obj_name, OBJ_RECTANGLE, win, t1, v1, t2, v2);
      ObjectSetInteger(0, obj_name, OBJPROP_BACK, true);
      ObjectSetInteger(0, obj_name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, obj_name, OBJPROP_HIDDEN, true);
     }
   else
     {
      ObjectMove(0, obj_name, 0, t1, v1);
      ObjectMove(0, obj_name, 1, t2, v2);
     }

   ObjectSetInteger(0, obj_name, OBJPROP_COLOR, clr);
  }

//+------------------------------------------------------------------+
//| Custom indicator initialization function                         |
//+------------------------------------------------------------------+
int init()
  {
   ENUM_TIMEFRAMES tf = EffectiveTimeFrame();

   ObjPrefix = "BBW_L_MTF_BG_" + Symbol() + "_" + IntegerToString(Period()) + "_" +
               GetTFString(tf) + "_" + IntegerToString(BBPeriod) + "_" +
               IntegerToString(StdDeviation) + "_";

   SetIndexBuffer(0, BLGBuffer);
   SetIndexStyle(0, DRAW_NONE);
   SetIndexEmptyValue(0, EMPTY_VALUE);

   SetIndexBuffer(1, BBWUp);
   SetIndexStyle(1, DRAW_LINE, STYLE_SOLID, 2, Up_color);
   SetIndexEmptyValue(1, EMPTY_VALUE);
   SetIndexLabel(1, "BBW Up");

   SetIndexBuffer(2, BBWDn);
   SetIndexStyle(2, DRAW_LINE, STYLE_SOLID, 2, Dn_color);
   SetIndexEmptyValue(2, EMPTY_VALUE);
   SetIndexLabel(2, "BBW Down");

   SetIndexBuffer(3, BBWUp_s);
   SetIndexStyle(3, DRAW_ARROW, EMPTY, EMPTY, Up_color);
   SetIndexArrow(3, 108);
   SetIndexEmptyValue(3, EMPTY_VALUE);
   SetIndexLabel(3, "BBW Up Signal");

   SetIndexBuffer(4, BBWDn_s);
   SetIndexStyle(4, DRAW_ARROW, EMPTY, EMPTY, Dn_color);
   SetIndexArrow(4, 108);
   SetIndexEmptyValue(4, EMPTY_VALUE);
   SetIndexLabel(4, "BBW Down Signal");

   string short_name = IndicatorName(tf);
   IndicatorShortName(short_name);
   SetIndexLabel(0, short_name);
   SetIndexDrawBegin(0, BBPeriod);

   IndicatorSetDouble(INDICATOR_LEVELVALUE, 0, Level_A);
   IndicatorSetDouble(INDICATOR_LEVELVALUE, 1, Level_B);

   return(0);
  }

//+------------------------------------------------------------------+
//| Custom indicator deinitialization function                       |
//+------------------------------------------------------------------+
void deinit()
  {
   ObjectsDeleteAll(0, ObjPrefix);
   ChartRedraw();
  }

//+------------------------------------------------------------------+
//| Momentum                                                         |
//+------------------------------------------------------------------+
int start()
  {
   int counted_bars = IndicatorCounted();

   if(Bars <= BBPeriod)
      return(0);

   if(counted_bars < 0)
      return(-1);

   ENUM_TIMEFRAMES tf = EffectiveTimeFrame();

   int limit = Bars - BBPeriod - 1;
   if(counted_bars > BBPeriod)
      limit = Bars - counted_bars - 1;
   if(limit < 0)
      limit = 0;

   if(counted_bars < 1)
     {
      for(int j = Bars - 1; j > limit; j--)
        {
         BLGBuffer[j] = EMPTY_VALUE;
         ClearPlotBuffers(j);
        }
     }

   int cached_shift = -999999;
   double cached_value = EMPTY_VALUE;

   int older_tf_idx = -1;
   double older_blg = EMPTY_VALUE;
   if(limit + 1 < Bars)
     {
      older_tf_idx = iBarShift(NULL, tf, Time[limit + 1], false);
      older_blg = CachedBBW(tf, older_tf_idx, cached_shift, cached_value);
     }

   for(int i = limit; i >= 0; i--)
     {
      int tf_idx = iBarShift(NULL, tf, Time[i], false);
      double current_blg = CachedBBW(tf, tf_idx, cached_shift, cached_value);
      BLGBuffer[i] = current_blg;

      if(current_blg == EMPTY_VALUE || older_blg == EMPTY_VALUE)
        {
         ClearPlotBuffers(i);
         older_tf_idx = tf_idx;
         older_blg = current_blg;
         continue;
        }

      bool prev_up = (i < Bars - 1 && BBWUp[i + 1] != EMPTY_VALUE);
      bool prev_dn = (i < Bars - 1 && BBWDn[i + 1] != EMPTY_VALUE);

      ClearPlotBuffers(i);

      if(tf_idx != older_tf_idx)
        {
         if((current_blg - older_blg) >= Up_point)
           {
            BBWUp[i] = current_blg;
            if(!prev_up)
               BBWUp_s[i] = current_blg;
           }
         else if((older_blg - current_blg) >= Dn_point)
           {
            BBWDn[i] = current_blg;
            if(!prev_dn)
               BBWDn_s[i] = current_blg;
           }
         else if(prev_up)
            BBWUp[i] = current_blg;
         else if(prev_dn)
            BBWDn[i] = current_blg;
        }
      else
        {
         if(prev_up)
            BBWUp[i] = current_blg;
         else if(prev_dn)
            BBWDn[i] = current_blg;
         else if(current_blg >= older_blg)
            BBWUp[i] = current_blg;
         else
            BBWDn[i] = current_blg;
        }

      older_tf_idx = tf_idx;
      older_blg = current_blg;
     }

// ---- 長方形オブジェクトによる水平背景（面）の描画 ----
   string short_name = IndicatorName(tf);
   int window_idx = WindowFind(short_name);

   if(window_idx >= 0)
     {
      double win_max = WindowPriceMax(window_idx);
      double win_min = WindowPriceMin(window_idx);

      if(BackgroundNeedsUpdate(window_idx, win_max, win_min))
        {
         datetime time_start = Time[Bars - 1];
         datetime time_end = Time[0] + TFSeconds((ENUM_TIMEFRAMES)Period()) * 200;

         UpdateBackgroundZone("AboveA", time_start, win_max, time_end, Level_A, Color_Above_A, window_idx);
         UpdateBackgroundZone("Middle", time_start, Level_A, time_end, Level_B, Color_Middle, window_idx);
         UpdateBackgroundZone("BelowB", time_start, Level_B, time_end, win_min, Color_Below_B, window_idx);

         ChartRedraw();
        }
     }

   return(0);
  }
//+------------------------------------------------------------------+
