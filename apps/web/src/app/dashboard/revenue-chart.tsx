"use client";

import React from "react";
import {
  ResponsiveContainer,
  BarChart,
  Bar,
  XAxis,
  YAxis,
  CartesianGrid,
  Tooltip,
} from "recharts";

interface RevenueChartProps {
  data: { month: string; revenue: number; expenses: number }[];
}

export default function RevenueChart({ data }: RevenueChartProps) {
  if (!data || data.length === 0) {
    return (
      <div className="flex flex-col items-center justify-center py-20 text-muted-foreground text-xs font-semibold">
        No financial transaction history available in DB.
      </div>
    );
  }

  return (
    <ResponsiveContainer width="100%" height={270}>
      <BarChart data={data} margin={{ top: 15, right: 10, left: -15, bottom: 0 }}>
        <CartesianGrid
          strokeDasharray="3 3"
          vertical={false}
          stroke="currentColor"
          className="text-slate-200 dark:text-slate-800"
          opacity={0.6}
        />
        <XAxis
          dataKey="month"
          stroke="currentColor"
          className="text-slate-600 dark:text-slate-400 font-medium"
          fontSize={11}
          tickLine={false}
          axisLine={false}
        />
        <YAxis
          stroke="currentColor"
          className="text-slate-600 dark:text-slate-400 font-medium"
          fontSize={11}
          tickLine={false}
          axisLine={false}
          tickFormatter={(v) => `₹${(v / 1000).toFixed(0)}k`}
        />
        <Tooltip
          cursor={{ fill: "rgba(148, 163, 184, 0.08)" }}
          content={({ active, payload, label }: any) => {
            if (active && payload && payload.length) {
              return (
                <div className="bg-slate-900 text-white border border-slate-800 p-3 rounded-xl shadow-xl text-xs space-y-1.5 pointer-events-none min-w-[160px] z-50">
                  <div className="flex items-center justify-between border-b border-slate-800 pb-1">
                    <span className="font-bold text-slate-200">{label}</span>
                    <span className="text-[10px] text-amber-400 font-semibold uppercase">Financials</span>
                  </div>
                  <div className="space-y-1 pt-0.5">
                    {payload.map((entry: any, index: number) => {
                      const valNum = Number(entry.value || 0);
                      const formattedVal =
                        valNum >= 100000
                          ? `₹${(valNum / 100000).toFixed(2)} Lakhs`
                          : `₹${valNum.toLocaleString("en-IN")}`;

                      return (
                        <div key={`item-${index}`} className="flex items-center justify-between gap-3">
                          <span className="flex items-center gap-1.5 font-medium text-xs text-slate-300">
                            <span className="w-2 h-2 rounded-full" style={{ backgroundColor: entry.color }} />
                            {entry.name || (entry.dataKey === "revenue" ? "Sales" : "Collections")}:
                          </span>
                          <span className="text-white font-bold text-xs tracking-tight">
                            {formattedVal}
                          </span>
                        </div>
                      );
                    })}
                  </div>
                </div>
              );
            }
            return null;
          }}
        />
        <Bar dataKey="revenue" name="Sales" fill="#2563eb" radius={[4, 4, 0, 0]} maxBarSize={40} />
        <Bar dataKey="expenses" name="Collections" fill="#f59e0b" radius={[4, 4, 0, 0]} maxBarSize={40} />
      </BarChart>
    </ResponsiveContainer>
  );
}
