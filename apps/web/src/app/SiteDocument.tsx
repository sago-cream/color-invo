import type { JSX, ReactNode } from 'react';
import type { Metadata } from 'next';

import { getCopy } from './i18n';
import type { Locale } from './site';
import { SITE } from './site';

import './global.css';

export const metadata: Metadata = {
    metadataBase: new URL(SITE.url),
    icons: {
        icon: '/favicon.png',
        apple: '/apple-touch-icon.png',
    },
};

interface SiteDocumentProps {
    readonly locale: Locale;
    readonly children: ReactNode;
}

export function SiteDocument({
    locale,
    children,
}: SiteDocumentProps): JSX.Element {
    return (
        <html lang={getCopy(locale).htmlLang}>
            <body>{children}</body>
        </html>
    );
}
