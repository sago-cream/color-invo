import {
    cpSync,
    existsSync,
    mkdirSync,
    mkdtempSync,
    readFileSync,
    rmSync,
    writeFileSync,
} from 'node:fs';
import { tmpdir } from 'node:os';
import { delimiter, dirname, join, resolve } from 'node:path';
import { expect, test } from 'bun:test';

test('preparation workflow accepts an omitted version and rejects a reused version', () => {
    const root = mkdtempSync(join(tmpdir(), 'colorinvo-prepare-test-'));
    const script = resolve('scripts/release/prepare.ts');
    const check = resolve('scripts/release/cli.ts');
    const run = (args: string[], env: Record<string, string> = {}) => {
        const result = Bun.spawnSync(args, {
            cwd: root,
            env: {
                ...process.env,
                PATH: `${dirname(process.execPath)}${delimiter}${process.env.PATH || ''}`,
                GITHUB_OUTPUT: '',
                GITHUB_ENV: '',
                RELEASE_SOURCE_SHA: '',
                ...env,
            },
            stdout: 'pipe',
            stderr: 'pipe',
        });
        if (result.exitCode) throw new Error(result.stderr.toString());
        return result.stdout.toString().trim();
    };
    try {
        mkdirSync(join(root, 'scripts/release'), { recursive: true });
        for (const name of ['prepare.ts', 'core.ts']) {
            cpSync(
                `scripts/release/${name}`,
                join(root, 'scripts/release', name)
            );
        }
        const packageJson = JSON.parse(readFileSync('package.json', 'utf8'));
        writeFileSync(
            join(root, 'package.json'),
            JSON.stringify({
                scripts: {
                    'release:prepare': packageJson.scripts['release:prepare'],
                },
            })
        );
        mkdirSync(join(root, 'release/changes'), { recursive: true });
        mkdirSync(join(root, 'apps/ios/ColorInvo.xcodeproj'), {
            recursive: true,
        });
        const project = join(
            root,
            'apps/ios/ColorInvo.xcodeproj/project.pbxproj'
        );
        writeFileSync(
            project,
            'MARKETING_VERSION = 0.5.2;\nMARKETING_VERSION = 0.5.2;\n'
        );
        run(['git', 'init', '--initial-branch=main']);
        run(['git', 'config', 'user.name', 'Release Fixture']);
        run(['git', 'config', 'user.email', 'fixture@example.invalid']);
        run(['git', 'add', '.']);
        run([
            'git',
            '-c',
            'commit.gpgsign=false',
            'commit',
            '-m',
            'chore: initial fixture',
        ]);
        const baseline = run(['git', 'rev-parse', 'HEAD']);
        const config = JSON.parse(readFileSync('release/config.json', 'utf8'));
        config.bootstrap.sourceSha = baseline;
        config.bootstrap.version = "0.5.2";
        writeFileSync(
            join(root, 'release/config.json'),
            JSON.stringify(config)
        );
        writeFileSync(join(root,'release/changes/58.json'), JSON.stringify({'en-US':'Show changes','zh-TW':'顯示更新'}));
        writeFileSync(join(root,'apps/ios/project.yml'),'MARKETING_VERSION: 0.5.2\nMARKETING_VERSION: 0.5.2\n');
        run(['git', 'add', '.']);
        run([
            'git',
            '-c',
            'commit.gpgsign=false',
            'commit',
            '-m',
            'feat(trains): show cancellations (#58)',
        ]);
        run(['git', '-c', 'commit.gpgsign=false', 'commit', '--allow-empty',
            '-m', 'chore(release): prepare 0.5.3']);
        const workflow = Bun.YAML.parse(
            readFileSync('.github/workflows/release-prepare.yml', 'utf8')
        );
        const invocation = workflow.jobs.prepare.steps.find(
            (step: { id?: string }) => step.id === 'prepare'
        ).run;
        const prepare = (automatic: boolean) =>
            run(['bash', '-eo', 'pipefail', '-c', invocation], {
                RELEASE_VERSION: '',
                RELEASE_PLATFORMS: 'ios',
                AUTOMATIC: String(automatic),
                GITHUB_OUTPUT: join(root, 'output'),
            });
        prepare(true);
        expect(existsSync(join(root, 'release/candidate.json'))).toBe(false);
        prepare(false);
        const candidate = JSON.parse(
            readFileSync(join(root, 'release/candidate.json'), 'utf8')
        );
        expect(candidate).toMatchObject({
            version: '0.5.3',
            previousVersion: '0.5.2',
            previousSha: baseline,
            platforms: ['ios'],
        });
        expect(readFileSync(project, 'utf8').match(/0\.5\.3/g)?.length).toBe(2);
        expect(
            readFileSync(join(root, 'release/notes/zh-TW.txt'), 'utf8')
        ).toContain('顯示更新');
        expect(run([process.execPath, check, 'check'])).toContain(
            'version=0.5.3'
        );
        expect(
            Bun.spawnSync([process.execPath, script, '0.5.2'], {
                cwd: root,
                stdout: 'pipe',
                stderr: 'pipe',
            }).exitCode
        ).not.toBe(0);
        writeFileSync(project, '// No marketing version settings');
        expect(() => run([process.execPath, check, 'check'])).toThrow(
            'Xcode marketing version missing'
        );
    } finally {
        rmSync(root, { recursive: true, force: true });
    }
});

test('iOS export preserves allocated versions and safely escapes manual profile names', () => {
    const root = mkdtempSync(join(tmpdir(), 'colorinvo-export-test-'));
    try {
        const file = join(root, 'ExportOptions.plist');
        const script = resolve('scripts/ios-common.sh');
        const result = Bun.spawnSync(
            [
                'bash',
                '-c',
                'source "$1"; ios_write_export_options_plist "$2"',
                'fixture',
                script,
                file,
            ],
            {
                env: {
                    ...process.env,
                    IOS_ENV_FILE: join(root, 'absent'),
                    IOS_EXPORT_METHOD_VALUE: 'app-store-connect',
                    IOS_EXPORT_DESTINATION_VALUE: 'export',
                    IOS_SIGNING_STYLE_VALUE: 'manual',
                    IOS_STRIP_SWIFT_SYMBOLS_VALUE: 'true',
                    IOS_UPLOAD_SYMBOLS_VALUE: 'true',
                    IOS_APP_PROFILE: 'App & Profile',
                    IOS_WIDGET_PROFILE: 'Widget & Profile',
                },
                stdout: 'pipe',
                stderr: 'pipe',
            }
        );
        expect(result.exitCode).toBe(0);
        const parse = Bun.spawnSync(
            [
                'python3',
                '-c',
                'import json,plistlib,sys;print(json.dumps(plistlib.load(open(sys.argv[1],"rb"))))',
                file,
            ],
            { stdout: 'pipe' }
        );
        const data = JSON.parse(parse.stdout.toString());
        expect(data.manageAppVersionAndBuildNumber).toBe(false);
        expect(data.provisioningProfiles['dev.hsichen.colorinvo']).toBe(
            'App & Profile'
        );
        expect(data.provisioningProfiles['dev.hsichen.colorinvo.widget']).toBe(
            'Widget & Profile'
        );
    } finally {
        rmSync(root, { recursive: true, force: true });
    }
});

test('automatic iOS export retains the existing Xcode-managed version behavior', () => {
    const root = mkdtempSync(join(tmpdir(), 'colorinvo-auto-export-test-'));
    try {
        const file = join(root, 'ExportOptions.plist');
        const result = Bun.spawnSync(
            ['bash', '-c', 'source "$1"; ios_write_export_options_plist "$2"', 'fixture', resolve('scripts/ios-common.sh'), file],
            { env: { ...process.env, IOS_ENV_FILE: join(root, 'absent'), IOS_EXPORT_METHOD_VALUE: 'app-store-connect',
                IOS_EXPORT_DESTINATION_VALUE: 'export', IOS_SIGNING_STYLE_VALUE: 'automatic', IOS_STRIP_SWIFT_SYMBOLS_VALUE: 'true',
                IOS_UPLOAD_SYMBOLS_VALUE: 'true' }, stdout: 'pipe', stderr: 'pipe' },
        );
        expect(result.exitCode).toBe(0);
        const parse = Bun.spawnSync(['python3', '-c', 'import json,plistlib,sys;print(json.dumps(plistlib.load(open(sys.argv[1],"rb"))))', file]);
        const data = JSON.parse(parse.stdout.toString());
        expect(data.signingStyle).toBe('automatic');
        expect(data.manageAppVersionAndBuildNumber).toBeUndefined();
        expect(data.provisioningProfiles).toBeUndefined();
    } finally {
        rmSync(root, { recursive: true, force: true });
    }
});

test('actual IPA app/widget versions are checked before publication', () => {
    const root = mkdtempSync(join(tmpdir(), 'colorinvo-ipa-test-'));
    try {
        const file = join(root, 'fixture.ipa');
        const create = Bun.spawnSync([
            'python3',
            '-c',
            `import plistlib,sys,zipfile
with zipfile.ZipFile(sys.argv[1],'w') as z:
 for path,bundle in [('Payload/ColorInvo.app/Info.plist','dev.hsichen.colorinvo'),('Payload/ColorInvo.app/PlugIns/ColorInvoWidget.appex/Info.plist','dev.hsichen.colorinvo.widget')]:
  z.writestr(path,plistlib.dumps(dict(CFBundleIdentifier=bundle,CFBundleShortVersionString='0.5.3',CFBundleVersion='6')))
`,
            file,
        ]);
        expect(create.exitCode).toBe(0);
        const args = [
            'python3',
            'scripts/release/verify-ipa.py',
            file,
            '0.5.3',
        ];
        expect(
            Bun.spawnSync([...args, '6'], { stdout: 'pipe', stderr: 'pipe' })
                .exitCode
        ).toBe(0);
        expect(
            Bun.spawnSync([...args, '7'], { stdout: 'pipe', stderr: 'pipe' })
                .exitCode
        ).not.toBe(0);
    } finally {
        rmSync(root, { recursive: true, force: true });
    }
});
