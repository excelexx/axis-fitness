/**
 * End-to-end through the real stack: React, the reducer, the encrypted vault and
 * fake-indexeddb. No mocks of our own code — if the crypto, the validators or
 * the sample generator break, these fail.
 */

import { beforeEach, describe, expect, it } from 'vitest';
import { render, screen, waitFor } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { IDBFactory } from 'fake-indexeddb';
import { App } from './App';
import { __resetDatabaseHandleForTests } from './storage/vault';

const PASSPHRASE = 'nine violet kettles orbit';

async function createVaultThroughTheUi(withSample = true) {
  const user = userEvent.setup();
  render(<App />);

  await screen.findByRole('heading', { name: /set a passphrase/iu });
  await user.type(screen.getByLabelText(/your name/iu), 'Sam Reyes');
  await user.type(screen.getByLabelText(/^passphrase$/iu), PASSPHRASE);
  await user.type(screen.getByLabelText(/repeat the passphrase/iu), PASSPHRASE);

  if (!withSample) {
    await user.click(screen.getByRole('button', { name: /start with sample history/iu }));
  }
  await user.click(screen.getByRole('button', { name: /create my vault/iu }));
  return user;
}

beforeEach(() => {
  globalThis.indexedDB = new IDBFactory();
  __resetDatabaseHandleForTests();
});

describe('first run', () => {
  it('refuses a weak passphrase before anything is written', async () => {
    const user = userEvent.setup();
    render(<App />);
    await screen.findByRole('heading', { name: /set a passphrase/iu });

    await user.type(screen.getByLabelText(/^passphrase$/iu), 'password');
    await user.type(screen.getByLabelText(/repeat the passphrase/iu), 'password');

    expect(screen.getByRole('button', { name: /create my vault/iu })).toBeDisabled();
  });

  it('refuses a passphrase that does not match its confirmation', async () => {
    const user = userEvent.setup();
    render(<App />);
    await screen.findByRole('heading', { name: /set a passphrase/iu });

    await user.type(screen.getByLabelText(/^passphrase$/iu), PASSPHRASE);
    await user.type(screen.getByLabelText(/repeat the passphrase/iu), 'nine violet kettles orbi');

    expect(screen.getByRole('button', { name: /create my vault/iu })).toBeDisabled();
    expect(screen.getByText(/do not match/iu)).toBeInTheDocument();
  });

  it('creates a vault and lands on Today with the sample record', async () => {
    await createVaultThroughTheUi();

    await waitFor(
      () => {
        expect(screen.getByText(/^Day \d+$/u)).toBeInTheDocument();
      },
      { timeout: 20_000 },
    );

    expect(screen.getByText(/day streak/iu)).toBeInTheDocument();
    expect(screen.getByText(/scan due now/iu)).toBeInTheDocument();
    expect(screen.getByText('Lower body')).toBeInTheDocument();
    expect(screen.getByText(/calf : waist/iu)).toBeInTheDocument();
  }, 30_000);

  it('starts genuinely empty when the sample history is declined', async () => {
    await createVaultThroughTheUi(false);

    await waitFor(
      () => {
        expect(screen.getByText(/nothing is being tracked yet/iu)).toBeInTheDocument();
      },
      { timeout: 20_000 },
    );
    expect(screen.queryByText(/scan due now/iu)).not.toBeInTheDocument();
  }, 30_000);
});

describe('once unlocked', () => {
  it('locks on demand and does not show the record until the passphrase is given again', async () => {
    const user = await createVaultThroughTheUi();
    await waitFor(
      () => {
        expect(screen.getByText(/^Day \d+$/u)).toBeInTheDocument();
      },
      { timeout: 20_000 },
    );

    await user.click(screen.getByRole('button', { name: /you/iu }));
    await user.click(screen.getByRole('button', { name: /lock now/iu }));

    expect(await screen.findByRole('heading', { name: /locked/iu })).toBeInTheDocument();
    expect(screen.queryByText(/day streak/iu)).not.toBeInTheDocument();

    await user.type(screen.getByLabelText(/^passphrase$/iu), 'the wrong passphrase entirely');
    await user.click(screen.getByRole('button', { name: /unlock/iu }));
    expect(await screen.findByText(/does not open this vault/iu)).toBeInTheDocument();
  }, 60_000);

  /**
   * The skin analysis all the way through the real stack: the sample history
   * writes a profile with each face scan, the vault validator lets it back out,
   * and the screen rebuilds the type, the readings and the routine from the
   * stored feature vector rather than from a cached copy of the prose.
   */
  it('shows the skin analysis, rebuilt from what the vault stored', async () => {
    const user = await createVaultThroughTheUi();
    await waitFor(
      () => {
        expect(screen.getByText(/^Day \d+$/u)).toBeInTheDocument();
      },
      { timeout: 20_000 },
    );

    await user.click(screen.getByRole('button', { name: /^face$/iu }));
    await user.click(await screen.findByText(/skin analysis/iu));

    // The type panel: a four-letter code, its axes, and the correction control
    // that is the only route a real label has into the model.
    expect(await screen.findByRole('heading', { name: /^skin$/iu })).toBeInTheDocument();
    expect(screen.getByText(/the four axes/iu)).toBeInTheDocument();
    expect(screen.getAllByRole('button', { name: /not right\?/iu }).length).toBeGreaterThan(0);

    // The readings, with the face map drawn from the measured regions.
    await user.click(screen.getByRole('button', { name: /^signs$/iu }));
    expect(await screen.findByText(/^readings$/iu)).toBeInTheDocument();
    // The reading was rebuilt from the vault, so the map is absent and says so
    // rather than drawing an unshaded face and implying nothing was found.
    expect(screen.getByText(/face map is rebuilt from the photographs/iu)).toBeInTheDocument();
    expect(
      screen.getByText(/does not screen for skin cancer|not check moles/iu),
    ).toBeInTheDocument();

    // The plan, which names ingredients and never a brand.
    await user.click(screen.getByRole('button', { name: /^plan$/iu }));
    expect(await screen.findByText(/what to buy/iu)).toBeInTheDocument();
    expect(screen.getByText(/never brands/iu)).toBeInTheDocument();
  }, 60_000);

  it('turns a typed goal into a measurement plan without leaving the device', async () => {
    const user = await createVaultThroughTheUi(false);
    await waitFor(
      () => {
        expect(screen.getByText(/nothing is being tracked yet/iu)).toBeInTheDocument();
      },
      { timeout: 20_000 },
    );

    await user.click(screen.getByRole('button', { name: /new goal/iu }));
    await user.type(
      screen.getByLabelText(/your goal/iu),
      'I want bigger calves without increasing my waist',
    );
    await user.click(screen.getByRole('button', { name: /^send$/iu }));

    expect(await screen.findByText(/here's what i'll measure/iu)).toBeInTheDocument();
    expect(screen.getByText(/lower body · daily/iu)).toBeInTheDocument();
    expect(screen.getByRole('button', { name: /build this scan set/iu })).toBeInTheDocument();
  }, 40_000);
});
