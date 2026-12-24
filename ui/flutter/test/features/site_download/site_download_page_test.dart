import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gopeed/api/model/downloader_config.dart';
import 'package:gopeed/api/model/webpage.dart';
import 'package:gopeed/core/capabilities/app_capabilities.dart';
import 'package:gopeed/core/capabilities/capability_rpc.dart';
import 'package:gopeed/core/capabilities/gopeed_capability.dart';
import 'package:gopeed/features/site_download/presentation/pages/site_download_page.dart';
import 'package:gopeed/shared/theme/app_component_themes.dart';
import 'package:gopeed/shared/theme/app_theme.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as shad;

void main() {
  test('webpage request and job cross the window boundary without losing options', () async {
    final codecs = createAppCapabilityCodecs();
    WebpageRequest? submitted;
    final registry = CapabilityRegistry(codecs)
      ..bind(GopeedMethods.startWebpageDownload, (request) {
        submitted = request;
        return 'job-9';
      })
      ..bind(
        GopeedMethods.getWebpageJob,
        (_) => const WebpageJob(
          id: 'job-9',
          status: 'done',
          file: '/downloads/Example_Full_save.zip',
          total: 2,
          completed: 1,
          failed: [WebpageFailure(url: 'https://example.com/x.png', reason: 'HTTP 404')],
        ),
      );
    const request = WebpageRequest(
      url: 'https://example.com/',
      dir: '/downloads',
      mode: 'html',
      exclude: ['images', 'media'],
      sameDomainOnly: true,
      maxResources: 50,
      maxResourceBytes: 1048576,
      maxTotalBytes: 10485760,
      concurrency: 4,
    );
    final id = await registry.invoke(GopeedMethods.startWebpageDownload.name, codecs.encode(request));
    expect(id, 'job-9');
    expect(submitted?.mode, 'html');
    expect(submitted?.exclude, ['images', 'media']);
    expect(submitted?.sameDomainOnly, isTrue);
    expect(submitted?.maxResources, 50);
    expect(submitted?.maxResourceBytes, 1048576);
    expect(submitted?.maxTotalBytes, 10485760);
    expect(submitted?.concurrency, 4);

    final job = codecs.decode<WebpageJob>(await registry.invoke(GopeedMethods.getWebpageJob.name, 'job-9'));
    expect(job.isDone, isTrue);
    expect(job.file, '/downloads/Example_Full_save.zip');
    expect(job.failed.single.reason, 'HTTP 404');
  });

  testWidgets('starts a job with the chosen options and shows progress, failures and the zip path', (tester) async {
    tester.view.physicalSize = const Size(1100, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    WebpageRequest? submitted;
    final registry = CapabilityRegistry(createAppCapabilityCodecs())
      ..bind(GopeedMethods.getConfig, (_) => DownloaderConfig(downloadDir: '/downloads'))
      ..bind(GopeedMethods.startWebpageDownload, (request) {
        submitted = request;
        return 'job-1';
      })
      ..bind(
        GopeedMethods.getWebpageJob,
        (_) => const WebpageJob(
          id: 'job-1',
          url: 'https://example.com/',
          status: 'done',
          dir: '/downloads/Example_Full_save.zip',
          file: '/downloads/Example_Full_save.zip',
          total: 3,
          completed: 2,
          failed: [WebpageFailure(url: 'https://example.com/missing.png', reason: 'HTTP 404')],
        ),
      );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appCapabilitiesProvider.overrideWithValue(AppCapabilities(LocalCapabilityInvoker(registry)))],
        child: shad.ShadcnApp(
          theme: AppTheme.light(),
          materialTheme: AppTheme.materialLight(),
          builder: (_, child) => AppComponentThemes(child: child!),
          home: const SiteDownloadPage(),
        ),
      ),
    );
    await tester.pump();

    await tester.enterText(find.byKey(const ValueKey('site-download-url-input')), 'https://example.com/');
    await tester.tap(find.byKey(const ValueKey('site-download-exclude-images')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('site-download-start-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(submitted?.url, 'https://example.com/');
    expect(submitted?.dir, '/downloads');
    expect(submitted?.mode, 'full');
    expect(submitted?.exclude, ['images']);
    expect(submitted?.concurrency, 8);
    expect(find.byKey(const ValueKey('site-download-done')), findsOneWidget);
    expect(find.textContaining('/downloads/Example_Full_save.zip'), findsOneWidget);
    expect(find.textContaining('HTTP 404'), findsOneWidget);
  });

  testWidgets('rejects a non-http URL without starting a job', (tester) async {
    var started = false;
    final registry = CapabilityRegistry(createAppCapabilityCodecs())
      ..bind(GopeedMethods.getConfig, (_) => DownloaderConfig(downloadDir: '/downloads'))
      ..bind(GopeedMethods.startWebpageDownload, (_) {
        started = true;
        return 'job-1';
      });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appCapabilitiesProvider.overrideWithValue(AppCapabilities(LocalCapabilityInvoker(registry)))],
        child: shad.ShadcnApp(
          theme: AppTheme.light(),
          materialTheme: AppTheme.materialLight(),
          builder: (_, child) => AppComponentThemes(child: child!),
          home: const SiteDownloadPage(),
        ),
      ),
    );
    await tester.pump();

    await tester.enterText(find.byKey(const ValueKey('site-download-url-input')), 'file:///etc/passwd');
    await tester.tap(find.byKey(const ValueKey('site-download-start-button')));
    await tester.pump();

    expect(started, isFalse);
    expect(find.byKey(const ValueKey('site-download-error')), findsOneWidget);
  });
}
