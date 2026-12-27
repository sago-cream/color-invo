import type { JSX } from 'react';
import Image from 'next/image';

import { getCopy } from './i18n';
import { SiteShell } from './LegalPage';
import { PaletteDemo } from './PaletteDemo';
import type { Locale } from './site';
import { SITE } from './site';
import { WidgetShowcase } from './WidgetShowcase';

export function HomePageContent({
    locale,
}: {
    readonly locale: Locale;
}): JSX.Element {
    const page = getCopy(locale).pages.home;
    return (
        <SiteShell currentPage='home' locale={locale}>
            <section className='homeHero'>
                <div className='homeHero__copy'>
                    <h1>
                        {page.titlePhrases.map((phrase) => (
                            <span key={phrase}>{phrase}</span>
                        ))}
                    </h1>
                    <p>{page.lede}</p>
                    <a className='appStoreCta' href={SITE.appStoreUrl}>
                        <Image
                            alt={page.appStoreBadge.alt}
                            height={83}
                            src={page.appStoreBadge.src}
                            width={250}
                        />
                    </a>
                </div>
                <WidgetShowcase locale={locale} />
            </section>
            <PaletteDemo locale={locale} />
            <section aria-labelledby='home-flow-title' className='homeSection'>
                <div className='homeGuide'>
                    <h2 id='home-flow-title'>
                        {page.introTitle.map((line) => (
                            <span key={line}>{line}</span>
                        ))}
                    </h2>
                    <div className='homeGuide__media'>
                        <Image
                            alt={page.demoAlt}
                            className='homeGuide__screen'
                            height={956}
                            src='/colorinvo-demo.png'
                            width={440}
                        />
                    </div>
                </div>
            </section>
            <section aria-labelledby='questions' className='homeSection'>
                <div className='featureBlock questions'>
                    <h2 id='questions'>{page.more.faq}</h2>
                    <div>
                        {page.more.questions.map(([question, answer]) => (
                            <details key={question}>
                                <summary>{question}</summary>
                                <p>{answer}</p>
                            </details>
                        ))}
                    </div>
                </div>
            </section>
        </SiteShell>
    );
}
