import { NextResponse } from "next/server";
import { prisma } from "@/lib/prisma";

function startOfDay(d: Date) {
  return new Date(d.getFullYear(), d.getMonth(), d.getDate());
}
function endOfDay(d: Date) {
  return new Date(d.getFullYear(), d.getMonth(), d.getDate(), 23, 59, 59, 999);
}
function startOfMonth(d: Date) {
  return new Date(d.getFullYear(), d.getMonth(), 1);
}

// In-memory cache for ultra-fast response
let cachedData: any = null;
let cacheExpiry = 0;
const CACHE_TTL_MS = 15_000; // 15 seconds cache

export async function GET() {
  const nowTime = Date.now();
  if (cachedData && nowTime < cacheExpiry) {
    return NextResponse.json(cachedData, {
      headers: {
        "Cache-Control": "public, max-age=15, stale-while-revalidate=30",
        "X-Cache": "HIT"
      }
    });
  }

  try {
    const now = new Date();
    const todayStart = startOfDay(now);
    const todayEnd = endOfDay(now);
    const monthStart = startOfMonth(now);

    const currentMonthNum = now.getMonth() + 1;
    const currentYearNum = now.getFullYear();
    const expenseStartOfMonth = new Date(now.getFullYear(), now.getMonth(), 1);

    // Construct 6-month chart date ranges
    const chartRanges: { start: Date; end: Date; label: string }[] = [];
    for (let m = 5; m >= 0; m--) {
      const d = new Date(now.getFullYear(), now.getMonth() - m, 1);
      const mEnd = new Date(d.getFullYear(), d.getMonth() + 1, 0, 23, 59, 59, 999);
      const mLabel = d.toLocaleDateString("en-IN", { month: "short", year: "2-digit" });
      chartRanges.push({ start: d, end: mEnd, label: mLabel });
    }

    const chartWindowStart = chartRanges[0].start;

    const [
      todaysSalesResult,
      todaysCollectionsResult,
      monthlySalesResult,
      pendingInvoices,
      totalRevenueResult,
      recentInvoices,
      allInvoicesForTop,
      allActiveProducts,
      monthlyExpensesResult,
      currentMonthSlips,
      leaveAttendance,
      inactiveWorkers,
      totalWorkersCount,
      presentWorkersCount,
      activeSitesCount,
      sitesList,
      pastInvoicesForChart,
      pastPaymentsForChart,
    ] = await Promise.all([
      // 1. Today's sales
      prisma.invoice.aggregate({
        _sum: { grandTotal: true },
        where: {
          invoiceDate: { gte: todayStart, lte: todayEnd },
          status: { not: "CANCELLED" },
        },
      }),
      // 2. Today's collections
      prisma.payment.aggregate({
        _sum: { amount: true },
        where: { paymentDate: { gte: todayStart, lte: todayEnd } },
      }),
      // 3. Monthly sales
      prisma.invoice.aggregate({
        _sum: { grandTotal: true },
        where: {
          invoiceDate: { gte: monthStart, lte: todayEnd },
          status: { not: "CANCELLED" },
        },
      }),
      // 4. Pending count & outstanding
      prisma.invoice.findMany({
        where: {
          status: { not: "CANCELLED" },
          paymentStatus: { in: ["UNPAID", "PARTIAL"] },
        },
        include: { payments: true },
      }),
      // 5. Total revenue
      prisma.invoice.aggregate({
        _sum: { grandTotal: true },
        _count: true,
        where: { status: { not: "CANCELLED" } },
      }),
      // 6. Recent invoices
      prisma.invoice.findMany({
        orderBy: { createdAt: "desc" },
        take: 5,
        include: { customer: true },
      }),
      // 7. Top customers & products (limit to recent 100 for high speed)
      prisma.invoice.findMany({
        where: { status: { not: "CANCELLED" } },
        orderBy: { createdAt: "desc" },
        take: 100,
        include: { customer: true, items: { include: { product: true } } },
      }),
      // 8. Low stock alert
      prisma.product.findMany({
        where: { status: "ACTIVE" },
        select: { id: true, name: true, stockQty: true, minStock: true }
      }),
      // 9. Monthly expenses
      prisma.expense.aggregate({
        _sum: { amount: true },
        where: { date: { gte: expenseStartOfMonth } }
      }),
      // 10. Payroll stats
      prisma.salarySlip.findMany({
        where: { month: currentMonthNum, year: currentYearNum },
        select: { netPay: true, paymentStatus: true }
      }),
      // 11. Leave attendance
      prisma.attendance.findMany({
        where: {
          date: { gte: todayStart, lte: todayEnd },
          status: { in: ["ABSENT", "LEAVE"] }
        },
        select: { id: true }
      }),
      // 12. Inactive workers count
      prisma.worker.count({
        where: { status: "ON_LEAVE" }
      }),
      // 13. Total workers count
      prisma.worker.count(),
      // 14. Present workers today count
      prisma.attendance.count({
        where: { date: { gte: todayStart, lte: todayEnd }, status: "PRESENT" }
      }),
      // 15. Active sites count
      prisma.site.count(),
      // 16. Real sites list from DB
      prisma.site.findMany({
        take: 5,
        include: { contract: true },
        orderBy: { createdAt: "desc" }
      }),

      // Consolidated chart queries (2 fast queries instead of 12 separate ones)
      prisma.invoice.findMany({
        where: { invoiceDate: { gte: chartWindowStart }, status: { not: "CANCELLED" } },
        select: { invoiceDate: true, grandTotal: true },
      }),
      prisma.payment.findMany({
        where: { paymentDate: { gte: chartWindowStart } },
        select: { paymentDate: true, amount: true },
      }),
    ]);

    const todaysSales = Number(todaysSalesResult._sum.grandTotal || 0);
    const todaysCollections = Number(todaysCollectionsResult._sum.amount || 0);
    const monthlySales = Number(monthlySalesResult._sum.grandTotal || 0);

    const pendingCount = pendingInvoices.length;
    const outstandingAmount = pendingInvoices.reduce((sum, inv) => {
      const paid = inv.payments.reduce((s, p) => s + Number(p.amount), 0);
      return sum + (Number(inv.grandTotal) - paid);
    }, 0);

    const totalRevenue = Number(totalRevenueResult._sum.grandTotal || 0);
    const totalInvoices = totalRevenueResult._count;

    // Fast in-memory bucketing for the 6-month chart
    const chartData = chartRanges.map((range) => {
      const sales = pastInvoicesForChart
        .filter((inv) => {
          const d = new Date(inv.invoiceDate);
          return d >= range.start && d <= range.end;
        })
        .reduce((sum, inv) => sum + Number(inv.grandTotal), 0);

      const collections = pastPaymentsForChart
        .filter((p) => {
          const d = new Date(p.paymentDate);
          return d >= range.start && d <= range.end;
        })
        .reduce((sum, p) => sum + Number(p.amount), 0);

      return {
        month: range.label,
        sales,
        collections,
      };
    });

    // Top customers (real DB)
    const customerTotals: Record<string, { id: string; name: string; total: number }> = {};
    allInvoicesForTop.forEach((inv) => {
      const key = inv.customerId;
      if (!customerTotals[key]) customerTotals[key] = { id: key, name: inv.customer?.companyName || inv.customer?.name || "Client", total: 0 };
      customerTotals[key].total += Number(inv.grandTotal);
    });
    const topCustomers = Object.values(customerTotals).sort((a, b) => b.total - a.total).slice(0, 5);

    const productTotals: Record<string, { id: string; name: string; qty: number; revenue: number }> = {};
    allInvoicesForTop.forEach((inv) => {
      inv.items.forEach((item) => {
        const key = item.productId || item.description;
        if (!productTotals[key]) productTotals[key] = { id: key, name: item.product?.name || item.description, qty: 0, revenue: 0 };
        productTotals[key].qty += Number(item.qty);
        productTotals[key].revenue += Number(item.amount);
      });
    });
    const topProducts = Object.values(productTotals).sort((a, b) => b.revenue - a.revenue).slice(0, 5);

    // Low stock products alert (real DB)
    const lowStockProducts = allActiveProducts
      .filter((p) => Number(p.stockQty) < Number(p.minStock))
      .map((p) => ({ id: p.id, name: p.name, stockQty: Number(p.stockQty), minStock: Number(p.minStock) }));

    // Monthly expenses (real DB)
    const monthlyExpenses = Number(monthlyExpensesResult._sum.amount || 0);

    // Payroll stats (real DB)
    let payrollPaid = 0;
    let payrollPending = 0;
    currentMonthSlips.forEach(s => {
      const net = Number(s.netPay);
      if (s.paymentStatus === "PAID") {
        payrollPaid += net;
      } else if (s.paymentStatus === "PARTIAL") {
        payrollPaid += net / 2;
        payrollPending += net / 2;
      } else {
        payrollPending += net;
      }
    });

    const workersOnLeaveToday = leaveAttendance.length + inactiveWorkers;

    const payload = {
      todaysSales,
      todaysCollections,
      monthlySales,
      pendingCount,
      outstandingAmount,
      totalRevenue,
      totalInvoices,
      chartData,
      recentInvoices,
      topCustomers,
      topProducts,
      lowStockProducts,
      monthlyExpenses,
      payrollPaid,
      payrollPending,
      workersOnLeaveToday,
      totalWorkersCount,
      presentWorkersCount,
      activeSitesCount,
      sitesList,
    };

    // Store in fast in-memory cache
    cachedData = payload;
    cacheExpiry = Date.now() + CACHE_TTL_MS;

    return NextResponse.json(payload, {
      headers: {
        "Cache-Control": "public, max-age=15, stale-while-revalidate=30",
        "X-Cache": "MISS"
      }
    });
  } catch (error: any) {
    console.error("Dashboard API error:", error);
    return NextResponse.json({ error: error.message }, { status: 500 });
  }
}
