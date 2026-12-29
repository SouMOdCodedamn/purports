// A Node test reporter that prints each failed test as a GitHub Actions annotation, so a
// failure shows on the pull request with the emulator's reason, without opening the logs.
// Used only in CI (npm run test:rules:ci).

const escapeData = (text) =>
  String(text).replace(/%/g, '%25').replace(/\r/g, '%0D').replace(/\n/g, '%0A');
const escapeProperty = (text) => escapeData(text).replace(/:/g, '%3A').replace(/,/g, '%2C');

export default async function* githubAnnotations(source) {
  for await (const event of source) {
    if (event.type !== 'test:fail' || event.data.details?.type === 'suite') continue;
    const error = event.data.details?.error;
    const reason = error?.cause?.message ?? error?.message ?? 'failed';
    yield `::error title=${escapeProperty(event.data.name)}::${escapeData(reason)}\n`;
  }
}
