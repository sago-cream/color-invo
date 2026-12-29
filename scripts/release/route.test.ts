import { expect, test } from 'bun:test';
import { route } from './route';

test('only an active iOS train receives automatic internal builds', () => {
    expect(route(['ios'], false, false, 'fix(ios): ink')).toBe('testflight');
    expect(route(['ios'], true, false, 'fix(ios): ink')).toBe('skip');
    expect(route(['ios'], false, false, 'ci: smoke [skip testflight]')).toBe(
        'skip'
    );
    expect(route(['android'], false, false, '')).toBe('skip');
    expect(route(['ios', 'android'], false, false, '')).toBe('skip');
    expect(route(['ios', 'android'], false, true, '')).toBe('prepared');
});

test('production approval depends on full tests at the selected binary source', async () => {
    const { jobs } = Bun.YAML.parse(
        await Bun.file('.github/workflows/release-publish.yml').text()
    );
    expect(jobs.publish.needs).toContain('regression');
    expect(jobs.regression.env.IOS_TEST_SCOPE).toBe('full');
    expect(jobs.regression.steps[0].with.ref).toBe(
        '${{ needs.candidate.outputs.sha }}'
    );
    expect(jobs.regression.steps.at(-1).run).toBe(
        'scripts/ios-check.sh --test'
    );
});
