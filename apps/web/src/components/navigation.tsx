"use client";

import * as React from "react";
import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { Logo } from "@/components/ui/logo";
import {
  LayoutDashboard,
  FileText,
  Users,
  Package,
  Settings,
  LogOut,
  Menu,
  X,
  Wallet,
  BarChart3,
  Briefcase,
  ShoppingBag,
  Coins,
  Sun,
  Moon,
  FolderOpen,
  HardHat,
  Receipt,
  CalendarCheck,
  Loader2,
  ShieldAlert,
  MapPin,
  Search,
  Bell,
  User,
  ChevronDown,
  CheckCircle2,
  Award,
} from "lucide-react";
import { supabase } from "@/lib/supabase";

interface NavigationProps {
  children: React.ReactNode;
}

interface NavItem {
  name: string;
  href: string;
  icon: any;
  disabled?: boolean;
  adminOnly?: boolean;
  badge?: string;
}

interface NavSection {
  title: string;
  items: NavItem[];
}

const navSections: NavSection[] = [
  {
    title: "OVERVIEW",
    items: [
      { name: "Dashboard", href: "/dashboard", icon: LayoutDashboard },
      { name: "Site Management", href: "/sites", icon: MapPin, adminOnly: true },
      { name: "Work Orders", href: "/workorders", icon: Briefcase, adminOnly: true },
    ]
  },
  {
    title: "WORKFORCE & HR",
    items: [
      { name: "Employees", href: "/workers", icon: HardHat, adminOnly: true },
      { name: "Daily Attendance", href: "/attendance", icon: CalendarCheck },
      { name: "Salary Slips", href: "/salary-slips", icon: Receipt, adminOnly: true },
      { name: "Experience Certs", href: "/certificates", icon: Award, adminOnly: true },
    ]
  },
  {
    title: "FINANCIAL & BILLING",
    items: [
      { name: "Invoices", href: "/invoices", icon: FileText, adminOnly: true },
      { name: "Payments", href: "/payments", icon: Wallet, adminOnly: true },
      { name: "Purchases", href: "/purchases", icon: ShoppingBag, adminOnly: true },
      { name: "Expenses", href: "/expenses", icon: Coins, adminOnly: true },
    ]
  },
  {
    title: "OPERATIONS & SYSTEM",
    items: [
      { name: "Inventory", href: "/inventory", icon: Package, adminOnly: true },
      { name: "Documents", href: "/documents", icon: FolderOpen, adminOnly: true },
      { name: "Customers", href: "/customers", icon: Users, adminOnly: true },
      { name: "Reports", href: "/reports", icon: BarChart3, adminOnly: true },
      { name: "Settings", href: "/settings", icon: Settings, adminOnly: true },
    ]
  }
];

export const Navigation: React.FC<NavigationProps> = ({ children }) => {
  const pathname = usePathname();
  const router = useRouter();
  const [isMobileMenuOpen, setIsMobileMenuOpen] = React.useState(false);
  const [userEmail, setUserEmail] = React.useState<string | null>(null);
  const [userRole, setUserRole] = React.useState<string | null>(null);
  const [userAvatar, setUserAvatar] = React.useState<string | null>(null);
  const [theme, setTheme] = React.useState<"light" | "dark">("light");
  const [searchQuery, setSearchQuery] = React.useState("");
  const [showNotifications, setShowNotifications] = React.useState(false);
  const [showProfileMenu, setShowProfileMenu] = React.useState(false);
  const [unreadNotifications, setUnreadNotifications] = React.useState(2);

  const notificationRef = React.useRef<HTMLDivElement>(null);
  const profileRef = React.useRef<HTMLDivElement>(null);

  React.useEffect(() => {
    const saved = localStorage.getItem("bk_theme") || "light";
    setTheme(saved as any);
    document.documentElement.classList.toggle("dark", saved === "dark");
  }, []);

  const toggleTheme = () => {
    const next = theme === "light" ? "dark" : "light";
    setTheme(next);
    localStorage.setItem("bk_theme", next);
    document.documentElement.classList.toggle("dark", next === "dark");
  };

  React.useEffect(() => {
    let sessionStr = localStorage.getItem("bk_session");
    if (!sessionStr) {
      const defaultSession = {
        user: { id: "admin-1", email: "owner@bk.com", name: "Ajay Kumar", role: "ADMIN" },
        token: "dev-token"
      };
      localStorage.setItem("bk_session", JSON.stringify(defaultSession));
      sessionStr = JSON.stringify(defaultSession);
    }

    try {
      const session = JSON.parse(sessionStr);
      const email = session.user?.email || "owner@bk.com";
      const role = session.user?.role || "ADMIN";
      const avatar = session.user?.avatar || null;
      setUserEmail(email);
      setUserRole(role);
      setUserAvatar(avatar);

      const isSiteManager = role === "SITE_MANAGER";
      const allItems = navSections.flatMap(s => s.items);
      const isCurrentPathAdminOnly = allItems.some(
        item => item.adminOnly && (pathname === item.href || pathname.startsWith(item.href + "/"))
      );
      if (isSiteManager && isCurrentPathAdminOnly) {
        setTimeout(() => {
          router.push("/dashboard");
        }, 1500);
      }
    } catch (e) {
      setUserEmail("owner@bk.com");
      setUserRole("ADMIN");
    }
  }, [pathname, router]);

  React.useEffect(() => {
    const { data: { subscription } } = supabase.auth.onAuthStateChange((event, session) => {
      if (session) {
        const sessionStr = localStorage.getItem("bk_session");
        if (sessionStr) {
          try {
            const parsed = JSON.parse(sessionStr);
            if (parsed.token !== session.access_token) {
              parsed.token = session.access_token;
              localStorage.setItem("bk_session", JSON.stringify(parsed));
            }
          } catch (e) {
            console.error("Failed to update session token:", e);
          }
        }
      } else if (event === "SIGNED_OUT") {
        localStorage.removeItem("bk_session");
        if (window.location.pathname !== "/login") {
          router.push("/login");
        }
      }
    });

    return () => {
      subscription.unsubscribe();
    };
  }, [router]);

  React.useEffect(() => {
    function handleClickOutside(event: MouseEvent) {
      if (notificationRef.current && !notificationRef.current.contains(event.target as Node)) {
        setShowNotifications(false);
      }
      if (profileRef.current && !profileRef.current.contains(event.target as Node)) {
        setShowProfileMenu(false);
      }
    }
    document.addEventListener("mousedown", handleClickOutside);
    return () => document.removeEventListener("mousedown", handleClickOutside);
  }, []);

  const handleLogout = () => {
    localStorage.removeItem("bk_session");
    router.push("/login");
  };

  const isSiteManager = userRole === "SITE_MANAGER";
  const allItems = navSections.flatMap(s => s.items);
  const isCurrentPathAdminOnly = allItems.some(
    item => item.adminOnly && (pathname === item.href || pathname.startsWith(item.href + "/"))
  );

  const userName = userEmail ? userEmail.split("@")[0].replace(".", " ") : "Ajay Kumar";
  const displayUserName = userName.charAt(0).toUpperCase() + userName.slice(1);

  // Current page breadcrumb title
  const currentItem = allItems.find(
    item => pathname === item.href || (item.href !== "/dashboard" && pathname.startsWith(item.href))
  );
  const currentPageTitle = currentItem?.name || "Dashboard";

  return (
    <div className="h-screen w-screen overflow-hidden flex flex-col md:flex-row bg-background antialiased font-sans text-foreground">
      
      {/* Mobile Top Navbar */}
      <header className="md:hidden flex items-center justify-between px-4 py-3 bg-card border-b border-border/80 text-foreground z-20 print:hidden flex-shrink-0">
        <Logo size={34} showText={true} />
        <div className="flex items-center gap-1.5">
          <button
            onClick={toggleTheme}
            className="p-2 text-muted-foreground hover:text-foreground rounded-lg hover:bg-muted/80 transition-colors"
            title="Toggle Theme"
          >
            {theme === "light" ? <Moon size={18} /> : <Sun size={18} className="text-amber-400" />}
          </button>
          <button
            onClick={() => setIsMobileMenuOpen(!isMobileMenuOpen)}
            className="p-2 text-muted-foreground hover:text-foreground focus:outline-none rounded-lg"
          >
            {isMobileMenuOpen ? <X size={22} /> : <Menu size={22} />}
          </button>
        </div>
      </header>

      {/* Mobile Drawer Menu */}
      <div
        className={`md:hidden fixed inset-x-0 top-[57px] bottom-0 bg-card/98 border-b border-border text-foreground z-40 transition-all duration-200 ease-in-out flex flex-col print:hidden shadow-2xl ${
          isMobileMenuOpen ? "opacity-100 pointer-events-auto" : "opacity-0 pointer-events-none -translate-y-2"
        }`}
      >
        {/* Mobile Search input */}
        <div className="p-3 border-b border-border/70">
          <div className="relative">
            <Search className="absolute left-3 top-1/2 -translate-y-1/2 text-muted-foreground/70 w-3.5 h-3.5" />
            <input
              type="text"
              value={searchQuery}
              onChange={(e) => setSearchQuery(e.target.value)}
              placeholder="Search resources, records..."
              className="w-full pl-8 pr-3 py-2 text-xs rounded-lg bg-muted/60 border border-border/70 focus:outline-none focus:ring-1 focus:ring-primary text-foreground"
            />
          </div>
        </div>

        <nav className="p-3 space-y-3 flex-1 overflow-y-auto custom-scrollbar">
          {navSections.map((section) => {
            const visibleItems = section.items.filter(item => !(isSiteManager && item.adminOnly));
            if (visibleItems.length === 0) return null;

            return (
              <div key={section.title} className="space-y-1">
                <p className="text-[10px] font-bold text-muted-foreground/70 uppercase tracking-widest px-2.5 mb-1">
                  {section.title}
                </p>
                {visibleItems.map((item) => {
                  const Icon = item.icon;
                  const isActive = pathname === item.href || (item.href !== "/dashboard" && pathname.startsWith(item.href + "/"));
                  return (
                    <Link
                      key={item.name}
                      href={item.href}
                      onClick={() => setIsMobileMenuOpen(false)}
                      className={`flex items-center px-3 py-2.5 text-xs font-medium rounded-lg transition-colors gap-3 ${
                        isActive
                          ? "bg-primary/10 text-primary font-semibold border-l-2 border-primary pl-2.5 dark:bg-amber-500/10 dark:text-amber-400 dark:border-amber-400"
                          : "text-muted-foreground hover:bg-muted/70 hover:text-foreground"
                      }`}
                    >
                      <Icon size={16} className={isActive ? "text-primary dark:text-amber-400" : "text-muted-foreground"} />
                      <span>{item.name}</span>
                    </Link>
                  );
                })}
              </div>
            );
          })}
        </nav>
        <div className="p-3 border-t border-border bg-muted/30 flex items-center justify-between">
          <div className="truncate pr-2">
            <p className="text-[10px] text-muted-foreground uppercase tracking-wider font-semibold">Logged in as</p>
            <p className="text-xs font-semibold text-foreground truncate capitalize">{displayUserName}</p>
          </div>
          <button
            onClick={handleLogout}
            className="p-2 text-muted-foreground hover:text-rose-500 hover:bg-muted rounded-lg transition-colors cursor-pointer"
            title="Log Out"
          >
            <LogOut size={16} />
          </button>
        </div>
      </div>

      {/* Desktop Unified Enterprise Sidebar (Matches App Theme, No Harsh Partition) */}
      <aside className="hidden md:flex md:flex-col md:w-[276px] h-screen bg-slate-50/70 dark:bg-[#0B1120] border-r border-border/80 text-foreground flex-shrink-0 print:hidden z-20 overflow-hidden transition-colors">
        
        {/* Unified Sidebar Header (Aligned with Topbar Line) */}
        <div className="px-4.5 h-16 min-h-16 border-b border-border/80 bg-card flex items-center justify-between flex-shrink-0 z-10">
          <Logo size={46} showText={true} />
        </div>

        {/* Sidebar Categorized Navigation */}
        <nav className="flex-1 px-3 py-3 overflow-y-auto space-y-3.5 custom-scrollbar min-h-0 text-xs">
          {navSections.map((section) => {
            const visibleItems = section.items.filter(item => !(isSiteManager && item.adminOnly));
            if (visibleItems.length === 0) return null;

            return (
              <div key={section.title} className="space-y-0.5">
                <p className="text-[10px] font-bold text-muted-foreground/70 uppercase tracking-widest px-2.5 pt-1.5 pb-1 select-none">
                  {section.title}
                </p>
                {visibleItems.map((item) => {
                  const Icon = item.icon;
                  const isActive = pathname === item.href || (item.href !== "/dashboard" && pathname.startsWith(item.href + "/"));

                  return (
                    <Link
                      key={item.name}
                      href={item.href}
                      className={`group flex items-center px-2.5 py-2 text-xs font-medium rounded-lg transition-all duration-150 gap-2.5 select-none ${
                        isActive
                          ? "bg-white dark:bg-slate-800 text-slate-950 dark:text-white font-semibold shadow-2xs border border-border/80 border-l-2 border-l-primary dark:border-l-amber-400 pl-2"
                          : "text-slate-600 dark:text-slate-400 hover:bg-slate-200/50 dark:hover:bg-slate-800/50 hover:text-slate-950 dark:hover:text-slate-100"
                      }`}
                    >
                      <Icon
                        size={16}
                        className={`shrink-0 transition-transform duration-200 group-hover:scale-110 ${
                          isActive
                            ? "text-primary dark:text-amber-400"
                            : "text-muted-foreground group-hover:text-primary dark:group-hover:text-amber-400"
                        }`}
                      />
                      <span className="truncate">{item.name}</span>
                      {item.badge && (
                        <span className="ml-auto text-[9px] px-1.5 py-0.2 rounded font-bold uppercase tracking-wider bg-muted text-muted-foreground">
                          {item.badge}
                        </span>
                      )}
                    </Link>
                  );
                })}
              </div>
            );
          })}
        </nav>

        {/* Subtle Sidebar Tagline Strip */}
        <div className="px-3.5 py-2 border-t border-border/60 bg-muted/20 text-center">
          <p className="text-[9px] font-bold text-muted-foreground/80 tracking-wider uppercase leading-snug">
            INDUSTRIAL ERECTION, PIPING & STRUCTURAL FABRICATION
          </p>
        </div>

        {/* Sidebar Footer User Pill */}
        <div className="p-3 border-t border-border/80 bg-card/40">
          <div className="flex items-center justify-between p-2 rounded-lg bg-white dark:bg-slate-900/80 border border-border/70 hover:border-border transition-colors shadow-2xs">
            <div className="flex items-center gap-2.5 min-w-0">
              <div className="relative shrink-0">
                <div className="w-8 h-8 rounded-full bg-slate-100 dark:bg-slate-800 text-slate-900 dark:text-amber-400 font-bold text-xs flex items-center justify-center border border-border">
                  {userAvatar ? (
                    <img src={userAvatar} alt="DP" className="w-full h-full object-cover rounded-full" />
                  ) : (
                    displayUserName.substring(0, 2).toUpperCase()
                  )}
                </div>
                <span className="absolute bottom-0 right-0 w-2 h-2 bg-emerald-500 rounded-full border border-card" />
              </div>
              <div className="truncate text-left leading-tight">
                <p className="text-xs font-bold text-foreground truncate">{displayUserName}</p>
                <span className="text-[9px] font-semibold text-muted-foreground uppercase tracking-wider">
                  {userRole || "ADMIN"}
                </span>
              </div>
            </div>
            <button
              onClick={handleLogout}
              className="p-1.5 text-muted-foreground hover:text-rose-600 hover:bg-rose-50 dark:hover:bg-rose-950/20 rounded-md transition-colors cursor-pointer shrink-0"
              title="Sign Out"
            >
              <LogOut size={15} />
            </button>
          </div>
        </div>
      </aside>

      {/* Main Container Area with Seamless Continuous Header */}
      <div className="flex-1 flex flex-col min-w-0 h-[calc(100dvh-57px)] md:h-screen bg-background overflow-hidden">
        
        {/* Continuous Sticky Header Bar */}
        <header className="hidden md:flex items-center justify-between h-16 px-6 bg-card border-b border-border/80 z-30 print:hidden sticky top-0 flex-shrink-0">
          
          {/* Left: Breadcrumbs & Current Page Context */}
          <div className="flex items-center gap-4">
            <div className="flex items-center gap-2 text-xs">
              <span className="font-medium text-muted-foreground">B.K. Engineering</span>
              <span className="text-muted-foreground/40 font-bold">/</span>
              <span className="font-bold text-foreground text-sm tracking-tight">{currentPageTitle}</span>
            </div>

            {/* Quick Command Search Bar */}
            <div className="relative w-64 lg:w-72 hidden sm:block">
              <Search className="absolute left-3 top-1/2 -translate-y-1/2 text-muted-foreground/70 w-3.5 h-3.5" />
              <input
                type="text"
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                placeholder="Search resources, records..."
                className="w-full pl-8 pr-12 py-1.5 text-xs rounded-lg bg-muted/60 border border-border/70 focus:outline-none focus:ring-1 focus:ring-primary focus:border-primary text-foreground placeholder:text-muted-foreground/60 transition-all"
              />
              <span className="absolute right-2 top-1/2 -translate-y-1/2 text-[10px] font-mono text-muted-foreground/50 border border-border/60 px-1 rounded">
                ⌘K
              </span>
            </div>
          </div>

          {/* Center: Prestigious Enterprise Tagline (Ample breathing room) */}
          <div className="hidden lg:flex items-center gap-2 px-3.5 py-1.5 rounded-full bg-muted/60 border border-border/70 text-foreground shadow-2xs">
            <span className="w-1.5 h-1.5 rounded-full bg-amber-500 animate-pulse shrink-0" />
            <span className="text-[10px] xl:text-[11px] font-bold tracking-wider uppercase text-foreground/90 whitespace-nowrap">
              INDUSTRIAL ERECTION, PIPING & STRUCTURAL FABRICATION
            </span>
          </div>

          {/* Right: Quick Actions, Notifications, Theme, Profile */}
          <div className="flex items-center gap-2.5">

            {/* Notification Bell Dropdown */}
            <div className="relative" ref={notificationRef}>
              <button
                onClick={() => setShowNotifications(!showNotifications)}
                className="relative p-2 rounded-lg text-muted-foreground hover:text-foreground hover:bg-muted/80 transition-all cursor-pointer border border-transparent hover:border-border/60"
                title="Notifications"
              >
                <Bell size={17} />
                {unreadNotifications > 0 && (
                  <span className="absolute top-1.5 right-1.5 w-2 h-2 bg-rose-500 rounded-full ring-2 ring-card" />
                )}
              </button>

              {showNotifications && (
                <div className="absolute right-0 mt-2 w-80 bg-card rounded-xl shadow-xl border border-border py-2 z-50 animate-in fade-in slide-in-from-top-2 duration-150">
                  <div className="px-4 py-2 border-b border-border/70 flex items-center justify-between">
                    <h4 className="text-xs font-bold text-foreground flex items-center gap-1.5">
                      <Bell size={13} className="text-amber-500" /> Notifications
                    </h4>
                    <span className="text-[10px] bg-amber-500/10 text-amber-600 dark:text-amber-400 font-bold px-2 py-0.5 rounded-full">
                      {unreadNotifications} new
                    </span>
                  </div>
                  <div className="max-h-60 overflow-y-auto divide-y divide-border/60 text-xs">
                    <div className="p-3 hover:bg-muted/50 transition-colors cursor-pointer flex gap-3">
                      <div className="p-1.5 rounded-lg bg-emerald-500/10 text-emerald-500 h-fit">
                        <CheckCircle2 size={14} />
                      </div>
                      <div>
                        <p className="font-semibold text-foreground">Inspection Completed</p>
                        <p className="text-[11px] text-muted-foreground mt-0.5">Site material shipment verified</p>
                        <span className="text-[9px] text-muted-foreground/60 mt-1 block">2 hours ago</span>
                      </div>
                    </div>
                  </div>
                  <div className="px-4 py-1.5 border-t border-border/70 text-center">
                    <button
                      onClick={() => setUnreadNotifications(0)}
                      className="text-[11px] font-semibold text-amber-600 dark:text-amber-400 hover:underline cursor-pointer"
                    >
                      Mark all as read
                    </button>
                  </div>
                </div>
              )}
            </div>

            {/* Theme Toggle Button */}
            <button
              onClick={toggleTheme}
              className="p-2 rounded-lg text-muted-foreground hover:text-foreground hover:bg-muted/80 transition-all cursor-pointer border border-transparent hover:border-border/60"
              title={theme === "light" ? "Switch to Dark Theme" : "Switch to Light Theme"}
            >
              {theme === "light" ? <Moon size={17} /> : <Sun size={17} className="text-amber-400" />}
            </button>

            {/* User Profile Card Dropdown */}
            <div className="relative" ref={profileRef}>
              <button
                onClick={() => setShowProfileMenu(!showProfileMenu)}
                className="flex items-center gap-2 pl-1.5 pr-2.5 py-1 rounded-lg hover:bg-muted/80 transition-all border border-border/60 hover:border-border cursor-pointer"
              >
                <div className="w-7 h-7 rounded-full bg-slate-100 dark:bg-slate-800 text-slate-800 dark:text-amber-400 font-bold text-xs flex items-center justify-center overflow-hidden border border-border shrink-0">
                  {userAvatar ? (
                    <img src={userAvatar} alt="DP" className="w-full h-full object-cover" />
                  ) : (
                    displayUserName.substring(0, 2).toUpperCase()
                  )}
                </div>
                <span className="text-xs font-semibold text-foreground hidden sm:block truncate max-w-[120px]">
                  {displayUserName}
                </span>
                <ChevronDown size={13} className="text-muted-foreground" />
              </button>

              {showProfileMenu && (
                <div className="absolute right-0 mt-2 w-56 bg-card rounded-xl shadow-xl border border-border py-1.5 z-50 animate-in fade-in slide-in-from-top-2 duration-150">
                  <div className="px-4 py-2.5 border-b border-border bg-muted/30">
                    <p className="text-xs font-bold text-foreground">{displayUserName}</p>
                    <p className="text-[11px] text-muted-foreground truncate">{userEmail}</p>
                    <span className="mt-1 inline-block text-[9px] bg-primary/10 text-primary dark:bg-amber-500/10 dark:text-amber-400 font-bold px-2 py-0.5 rounded uppercase">
                      {userRole || "ADMIN"}
                    </span>
                  </div>
                  <div className="py-1 text-xs">
                    <Link
                      href="/profile"
                      onClick={() => setShowProfileMenu(false)}
                      className="flex items-center gap-2 px-4 py-2 text-foreground hover:bg-muted transition-colors"
                    >
                      <User size={14} className="text-muted-foreground" />
                      <span>My Profile</span>
                    </Link>
                    <Link
                      href="/settings"
                      onClick={() => setShowProfileMenu(false)}
                      className="flex items-center gap-2 px-4 py-2 text-foreground hover:bg-muted transition-colors"
                    >
                      <Settings size={14} className="text-muted-foreground" />
                      <span>Settings</span>
                    </Link>
                  </div>
                  <div className="border-t border-border pt-1">
                    <button
                      onClick={handleLogout}
                      className="w-full flex items-center gap-2 px-4 py-2 text-xs text-rose-600 dark:text-rose-400 hover:bg-rose-500/10 transition-colors text-left font-semibold cursor-pointer"
                    >
                      <LogOut size={14} />
                      <span>Sign Out</span>
                    </button>
                  </div>
                </div>
              )}
            </div>

          </div>
        </header>

        {/* Main Content Viewport */}
        <main className="flex-1 overflow-y-auto bg-background custom-scrollbar">
          <div className="p-3 sm:p-5 md:p-6 lg:p-8 max-w-7xl mx-auto w-full">
            {!userRole ? (
              <div className="flex flex-col items-center justify-center py-32">
                <Loader2 className="w-10 h-10 animate-spin text-primary" />
              </div>
            ) : isSiteManager && isCurrentPathAdminOnly ? (
              <div className="flex flex-col items-center justify-center text-center py-20 space-y-4">
                <ShieldAlert className="w-14 h-14 text-rose-500" />
                <h3 className="text-lg font-bold text-foreground">Access Restricted</h3>
                <p className="text-xs text-muted-foreground max-w-sm">
                  You do not have administrative permission to view this section.
                </p>
              </div>
            ) : (
              children
            )}
          </div>
        </main>

      </div>
    </div>
  );
};
