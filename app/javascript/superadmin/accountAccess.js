const ALL_ACCOUNTS_CHECKBOX_ID = 'typebot_bot_assign_to_all_accounts';

// "Give access to all existing accounts" and the account list stay consistent: checking the box
// selects every account, and leaving any account out of the list unchecks the box.
export const initializeAccountAccess = () => {
  const select = document.querySelector('[data-account-access-select]');
  const allAccounts = document.getElementById(ALL_ACCOUNTS_CHECKBOX_ID);
  if (!select || !allAccounts) return;

  const options = [...select.options];
  const everyAccountSelected = () =>
    options.length > 0 && options.every(option => option.selected);

  allAccounts.addEventListener('change', () => {
    if (!allAccounts.checked) return;
    options.forEach(option => {
      option.selected = true;
    });
  });
  select.addEventListener('change', () => {
    allAccounts.checked = everyAccountSelected();
  });
  allAccounts.checked = everyAccountSelected();
};
