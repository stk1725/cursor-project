//+------------------------------------------------------------------+
//|                                                      stk_BBW.mq4 |
//|                                                     　　　 　  MTF版 |
//|                                                              stk |
//+------------------------------------------------------------------+
#property copyright "stk"
#property link      "https://stk.com"
#property version   " 2026.06.21"
#property description "stk_BBW  with Multi-Timeframe (MTF) Functionality"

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
extern ENUM_TIMEFRAMES TimeFrame         = PERIOD_H1;
extern int           BBPeriod          = 20;                   // 期間
extern int           StdDeviation      = 2;
extern color         Up_color          = clrAqua;              // 上昇_color
extern color         Dn_color          = clrMagenta;           // 下降_color
extern double        Up_point          = 0.0003;               // 上昇_point
extern double        Dn_point          = 0.0003;               // 下降_point

// ---- 色分けのための2つの判定数値設定 ----
extern double        Level_A           = 0.0015;               // ラインA (これ以上でColor_Above_Aの色)
extern double        Level_B           = 0.0005;               // ラインB (これ以下でColor_Below_Bの色)

// ---- 背景ゾーンの色設定 ----
extern color         Color_Above_A     = clrMistyRose;         // ラインA以上の背景色（淡い赤）
extern color         Color_Middle      = clrLightYellow;       // ラインAとラインBの間の背景色（淡い黄）
extern color         Color_Below_B     = clrLightCyan;         // ラインB以下の背景色（淡い青）

//---- buffers
double BLGBuffer[];
double BBWUp[];
double BBWDn[];
double BBWUp_s[];
double BBWDn_s[];

// オブジェクト識別用の共通プレフィックス
string ObjPrefix = "BBW_L_MTF_BG_";

//+------------------------------------------------------------------+
//| 表示・計算に使う時間足を確定する補助関数                          |
//+------------------------------------------------------------------+
ENUM_TIMEFRAMES ResolveTimeFrame(ENUM_TIMEFRAMES tf)
  {
   if(tf == PERIOD_CURRENT)
      tf = (ENUM_TIMEFRAMES)Period();
   if(tf < Period())
      tf = (ENUM_TIMEFRAMES)Period();
   return(tf);
  }

//+------------------------------------------------------------------+
//| 時間足の数値をわかりやすい文字列に変換する補助関数                |
//+------------------------------------------------------------------+
string GetTFString(ENUM_TIMEFRAMES tf)
  {
   tf = ResolveTimeFrame(tf);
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
//| Custom indicator initialization function                         |
//+------------------------------------------------------------------+
int init()
  {
   SetIndexBuffer(0,BLGBuffer);
   SetIndexStyle(0,DRAW_NONE);

   SetIndexBuffer(1,BBWUp);
   SetIndexStyle(1,DRAW_LINE,STYLE_SOLID,2,Up_color);

   SetIndexBuffer(2,BBWDn);
   SetIndexStyle(2,DRAW_LINE,STYLE_SOLID,2,Dn_color);

   SetIndexBuffer(3,BBWUp_s);
   SetIndexStyle(3,DRAW_ARROW,EMPTY,EMPTY,Up_color);
   SetIndexArrow(3,108);

   SetIndexBuffer(4,BBWDn_s);
   SetIndexStyle(4,DRAW_ARROW,EMPTY,EMPTY,Dn_color);
   SetIndexArrow(4,108);

   string short_name="Bandswidth-L-MTF-"+GetTFString(TimeFrame)+"("+IntegerToString(BBPeriod)+","+IntegerToString(StdDeviation)+")";
   IndicatorShortName(short_name);
   SetIndexLabel(0,short_name);

   SetIndexDrawBegin(0,BBPeriod);

   IndicatorSetInteger(INDICATOR_LEVELS, 2);
   IndicatorSetDouble(INDICATOR_LEVELVALUE, 0, Level_A);
   IndicatorSetDouble(INDICATOR_LEVELVALUE, 1, Level_B);

   return(0);
  }

//+------------------------------------------------------------------+
//| Custom indicator deinitialization function                       |
//+------------------------------------------------------------------+
void deinit()
  {
   string current_tf_prefix = ObjPrefix + GetTFString(TimeFrame) + "_";
   ObjectsDeleteAll(0, current_tf_prefix);
   ChartRedraw();
  }

//+------------------------------------------------------------------+
//| Momentum                                                         |
//+------------------------------------------------------------------+
int start()
  {
   int i,counted_bars=IndicatorCounted();

   if(Bars<=BBPeriod)
      return(0);

   if(counted_bars<1)
      for(i=1; i<=BBPeriod; i++)
         BLGBuffer[Bars-i]=0.0;

   ENUM_TIMEFRAMES tf = ResolveTimeFrame(TimeFrame);

   i=Bars-BBPeriod-1;
   if(counted_bars>=BBPeriod)
      i=Bars-counted_bars-1;
   while(i >= 0)
     {
      int tf_idx = iBarShift(NULL, tf, Time[i], false);

      BLGBuffer[i]= (iBands(NULL,tf,BBPeriod,StdDeviation,0,PRICE_CLOSE,MODE_UPPER,tf_idx) - iBands(NULL,tf,BBPeriod,StdDeviation,0,PRICE_CLOSE,MODE_LOWER,tf_idx))
                    /iMA(NULL,tf,BBPeriod,0,MODE_SMA,PRICE_CLOSE,tf_idx);

      int tf_idx_prev = iBarShift(NULL, tf, Time[i+1], false);
      double prev_blg = (iBands(NULL,tf,BBPeriod,StdDeviation,0,PRICE_CLOSE,MODE_UPPER,tf_idx_prev) - iBands(NULL,tf,BBPeriod,StdDeviation,0,PRICE_CLOSE,MODE_LOWER,tf_idx_prev))
                        /iMA(NULL,tf,BBPeriod,0,MODE_SMA,PRICE_CLOSE,tf_idx_prev);

      if(tf_idx != tf_idx_prev)
        {
         if((BLGBuffer[i] - prev_blg) >= Up_point)
           {
            BBWUp[i] = BLGBuffer[i];
            BBWDn[i] = EMPTY_VALUE;
            if(i < Bars-1 && BBWUp[i+1] == EMPTY_VALUE)
               BBWUp_s[i] = BLGBuffer[i];
            BBWDn_s[i] = EMPTY_VALUE;
           }
         else
            if((prev_blg - BLGBuffer[i]) >= Dn_point)
              {
               BBWDn[i] = BLGBuffer[i];
               BBWUp[i] = EMPTY_VALUE;
               if(i < Bars-1 && BBWDn[i+1] == EMPTY_VALUE)
                  BBWDn_s[i] = BLGBuffer[i];
               BBWUp_s[i] = EMPTY_VALUE;
              }
            else
              {
               if(i < Bars-1 && BBWUp[i+1] != EMPTY_VALUE)
                 {
                  BBWUp[i] = BLGBuffer[i];
                  BBWDn[i] = EMPTY_VALUE;
                 }
               else
                  if(i < Bars-1 && BBWDn[i+1] != EMPTY_VALUE)
                    {
                     BBWDn[i] = BLGBuffer[i];
                     BBWUp[i] = EMPTY_VALUE;
                    }
                  else
                    {
                     BBWUp[i] = EMPTY_VALUE;
                     BBWDn[i] = EMPTY_VALUE;
                    }
               BBWUp_s[i] = EMPTY_VALUE;
               BBWDn_s[i] = EMPTY_VALUE;
              }
        }
      else
        {
         if(i < Bars-1 && BBWUp[i+1] != EMPTY_VALUE)
           {
            BBWUp[i] = BLGBuffer[i];
            BBWDn[i] = EMPTY_VALUE;
           }
         else
            if(i < Bars-1 && BBWDn[i+1] != EMPTY_VALUE)
              {
               BBWDn[i] = BLGBuffer[i];
               BBWUp[i] = EMPTY_VALUE;
              }
            else
              {
               if(i < Bars-1 && (BLGBuffer[i] - BLGBuffer[i+1] >= 0))
                 {
                  BBWUp[i] = BLGBuffer[i];
                  BBWDn[i] = EMPTY_VALUE;
                 }
               else
                 {
                  BBWDn[i] = BLGBuffer[i];
                  BBWUp[i] = EMPTY_VALUE;
                 }
              }
         BBWUp_s[i] = EMPTY_VALUE;
         BBWDn_s[i] = EMPTY_VALUE;
        }

      i--;
     }

// ---- 長方形オブジェクトによる美しい水平背景（面）の描画 ----
   string short_name="Bandswidth-L-MTF-"+GetTFString(tf)+"("+IntegerToString(BBPeriod)+","+IntegerToString(StdDeviation)+")";
   int window_idx = WindowFind(short_name);

   if(window_idx >= 0)
     {
      double win_max = WindowPriceMax(window_idx);
      double win_min = WindowPriceMin(window_idx);

      datetime time_start = Time[Bars-1];
      // 【修正】Time を確実に Time[0] に変更しました
      datetime time_end = Time[0] + PeriodSeconds() * 200;

      string tf_str = GetTFString(tf) + "_";
      UpdateBackgroundZone(tf_str + "AboveA", time_start, win_max, time_end, Level_A, Color_Above_A, window_idx);
      UpdateBackgroundZone(tf_str + "Middle", time_start, Level_A, time_end, Level_B, Color_Middle, window_idx);
      UpdateBackgroundZone(tf_str + "BelowB", time_start, Level_B, time_end, win_min, Color_Below_B, window_idx);

      ChartRedraw();
     }

   return(0);
  }

//+------------------------------------------------------------------+
//| 背景ゾーンオブジェクトを作成・更新する補助関数                      |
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
      ObjectSetInteger(0, obj_name, OBJPROP_TIME, 0, t1);
      ObjectSetDouble(0, obj_name, OBJPROP_PRICE, 0, v1);
      ObjectSetInteger(0, obj_name, OBJPROP_TIME, 1, t2);
      ObjectSetDouble(0, obj_name, OBJPROP_PRICE, 1, v2);
     }

   ObjectSetInteger(0, obj_name, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, obj_name, OBJPROP_FILL, true);
  }
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
