import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "Between Us",
  description: "A private place for two",
  robots: { index: false, follow: false },
};

export default function RootLayout({ children }: LayoutProps<"/">) {
  return (
    <html lang="en">
      <body>
        <main>{children}</main>
      </body>
    </html>
  );
}
