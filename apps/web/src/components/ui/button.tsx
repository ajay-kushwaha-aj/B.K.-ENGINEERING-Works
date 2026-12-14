import * as React from "react";

export interface ButtonProps extends React.ButtonHTMLAttributes<HTMLButtonElement> {
  variant?: "primary" | "secondary" | "outline" | "ghost" | "danger";
  size?: "sm" | "md" | "lg";
  isLoading?: boolean;
}

export const Button = React.forwardRef<HTMLButtonElement, ButtonProps>(
  ({ className = "", variant = "primary", size = "md", isLoading, children, disabled, ...props }, ref) => {
    const baseStyles =
      "inline-flex items-center justify-center gap-2 font-medium rounded-lg transition-colors duration-150 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-offset-2 focus-visible:ring-offset-background disabled:opacity-50 disabled:pointer-events-none cursor-pointer whitespace-nowrap select-none";

    const variants = {
      primary:
        "bg-primary text-white hover:bg-[#172e6e] dark:bg-blue-600 dark:hover:bg-blue-700 shadow-xs",
      secondary:
        "bg-secondary text-slate-950 hover:bg-amber-400 shadow-xs font-semibold",
      outline:
        "border border-border bg-card text-foreground hover:bg-muted/80 hover:border-slate-300 dark:hover:border-slate-700 shadow-2xs",
      ghost:
        "bg-transparent text-foreground hover:bg-muted/80 focus-visible:ring-offset-0",
      danger:
        "bg-danger text-white hover:bg-red-600 shadow-xs",
    };

    const sizes = {
      sm: "h-8.5 px-3 text-xs",
      md: "h-10 px-4 text-sm",
      lg: "h-11 px-5 text-base",
    };

    const combinedClassName = `${baseStyles} ${variants[variant]} ${sizes[size]} ${className}`;

    return (
      <button
        ref={ref}
        disabled={disabled || isLoading}
        className={combinedClassName}
        {...props}
      >
        {isLoading ? (
          <span className="flex items-center gap-2">
            <svg className="animate-spin h-4 w-4 text-current" fill="none" viewBox="0 0 24 24">
              <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" />
              <path
                className="opacity-75"
                fill="currentColor"
                d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
              />
            </svg>
            <span>Loading...</span>
          </span>
        ) : (
          children
        )}
      </button>
    );
  }
);

Button.displayName = "Button";
