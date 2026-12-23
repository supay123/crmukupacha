import { shallowMount } from '@vue/test-utils';
import { ref } from 'vue';

import Index from '../Index.vue';

const bots = ref([]);
const dispatch = vi.fn();

vi.mock('dashboard/composables/store', () => ({
  useStore: () => ({ dispatch }),
  useMapGetter: key =>
    key === 'agentBots/getBots' ? bots : ref({ isFetching: false }),
}));
vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));

const mountComponent = () =>
  shallowMount(Index, {
    global: {
      mocks: { $t: key => key },
      stubs: {
        SettingsLayout: { template: '<main><slot name="body" /></main>' },
        BaseTable: {
          props: ['items'],
          template: '<div><slot name="row" :items="items" /></div>',
        },
        BaseTableRow: { template: '<div class="row"><slot /></div>' },
        BaseTableCell: { template: '<div><slot /></div>' },
        Button: { template: '<button class="action" />' },
      },
    },
  });

const botRow = (wrapper, name) =>
  wrapper.findAll('.row').find(row => row.text().includes(name));

describe('Agent bots settings page', () => {
  beforeEach(() => {
    bots.value = [
      { id: 1, name: 'My webhook bot', bot_type: 'webhook', system_bot: false },
      {
        id: 2,
        name: 'Installation bot',
        bot_type: 'webhook',
        system_bot: true,
      },
      { id: 3, name: 'Sales typebot', bot_type: 'typebot', system_bot: true },
    ];
  });

  it('labels a shared Typebot bot as Typebot instead of System', () => {
    const wrapper = mountComponent();

    expect(botRow(wrapper, 'Sales typebot').text()).toContain(
      'AGENT_BOTS.TYPEBOT_BOT_BADGE'
    );
    expect(botRow(wrapper, 'Sales typebot').text()).not.toContain(
      'AGENT_BOTS.GLOBAL_BOT_BADGE'
    );
    expect(botRow(wrapper, 'Installation bot').text()).toContain(
      'AGENT_BOTS.GLOBAL_BOT_BADGE'
    );
  });

  it('only offers edit and delete for the bots of the account', () => {
    const wrapper = mountComponent();

    expect(botRow(wrapper, 'My webhook bot').findAll('.action')).toHaveLength(
      2
    );
    expect(botRow(wrapper, 'Installation bot').findAll('.action')).toHaveLength(
      0
    );
    expect(botRow(wrapper, 'Sales typebot').findAll('.action')).toHaveLength(0);
  });
});
