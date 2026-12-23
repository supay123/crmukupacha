import { initializeAccountAccess } from './accountAccess';

const renderForm = selectedIds => {
  document.body.innerHTML = `
    <form>
      <select multiple data-account-access-select>
        <option value="1" ${selectedIds.includes(1) ? 'selected' : ''}>Acme Inc</option>
        <option value="2" ${selectedIds.includes(2) ? 'selected' : ''}>Acme Org</option>
      </select>
      <input type="checkbox" id="typebot_bot_assign_to_all_accounts">
    </form>`;
  initializeAccountAccess();
  return {
    select: document.querySelector('select'),
    checkbox: document.getElementById('typebot_bot_assign_to_all_accounts'),
  };
};

const selectedValues = select =>
  [...select.selectedOptions].map(option => option.value);

describe('Typebot account access', () => {
  it('selects every account when the box is checked', () => {
    const { select, checkbox } = renderForm([2]);

    checkbox.checked = true;
    checkbox.dispatchEvent(new Event('change'));

    expect(selectedValues(select)).toEqual(['1', '2']);
  });

  it('unchecks the box as soon as an account is left out', () => {
    const { select, checkbox } = renderForm([1, 2]);
    expect(checkbox.checked).toBe(true);

    select.options[0].selected = false;
    select.dispatchEvent(new Event('change'));

    expect(checkbox.checked).toBe(false);
  });

  it('checks the box when the last missing account is selected by hand', () => {
    const { select, checkbox } = renderForm([1]);
    expect(checkbox.checked).toBe(false);

    select.options[1].selected = true;
    select.dispatchEvent(new Event('change'));

    expect(checkbox.checked).toBe(true);
  });

  it('keeps the chosen accounts when the box is unchecked', () => {
    const { select, checkbox } = renderForm([1, 2]);

    checkbox.checked = false;
    checkbox.dispatchEvent(new Event('change'));

    expect(selectedValues(select)).toEqual(['1', '2']);
  });

  it('does nothing on a form without the account list', () => {
    document.body.innerHTML = '<form></form>';

    expect(() => initializeAccountAccess()).not.toThrow();
  });
});
