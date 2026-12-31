import { notFound } from "next/navigation";

/** What someone sees when they open their private link in a browser. The app does the signing in. */
export default async function Invite({ params }: PageProps<"/in/[token]">) {
  const { token } = await params;
  if (!/^[\w-]{8,100}$/.test(token)) notFound();
  return (
    <>
      <h1>This link is just for you</h1>
      <p>First, install Between Us from the TestFlight invite you were sent. Then come back to this page and tap the button.</p>
      <a className="button" href={`betweenus://in/${token}`}>Open Between Us</a>
      <p className="soft">If the button doesn’t work, copy this code and paste it into the app:</p>
      <p className="code">{token}</p>
      <p className="soft">Anyone with this link can get into your side, so don’t pass it on.</p>
    </>
  );
}
