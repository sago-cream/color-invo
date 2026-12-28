import type { JSX, ReactNode } from 'react';

import { SiteDocument } from '../SiteDocument';

export { metadata } from '../SiteDocument';

export default function Layout({
    children,
}: {
    readonly children: ReactNode;
}): JSX.Element {
    return <SiteDocument locale='en'>{children}</SiteDocument>;
}
