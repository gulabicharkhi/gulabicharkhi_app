// ============================================================
// Starting text of the editable Menu pages.
// This is only used the first time a page is opened (it is then saved in MongoDB)
// and when an admin presses "Reset to default". After that the database is the source.
// ============================================================

const DEFAULTS = {
  rules: {
    title: 'Rules & Regulations',
    subtitle: 'Play fair, fly safe',
    intro: 'These rules apply to every Gulabi Charkhi match and tournament. Captains are responsible for their whole team.',
    sections: [
      { icon: 'groups', title: 'Teams', points: [
        'Every team has one captain. Only the captain can send / accept a challenge, start and end a match.',
        'A player can be in only one team at a time.',
        'Both captains must press Start Battle before a match goes live.',
      ] },
      { icon: 'health_and_safety', title: 'Safety first', points: [
        'Do not fly on or near roofs without a railing, roads, railway lines or high-tension wires.',
        'Chinese / metal / glass-coated manja is banned. Use only cotton thread.',
        'Keep away from birds - stop flying early morning and late evening when they are active.',
        'Never run after a kite on the road. A kite is not worth an accident.',
      ] },
      { icon: 'handshake', title: 'Fair play', points: [
        'No fake cut claims. A false claim can be rejected and repeated false claims can get a player blocked.',
        "Respect the opposing captain's decision on a claim. Use the reject reason to explain.",
        'No abusive language in chat, community or messages.',
      ] },
      { icon: 'schedule', title: 'Match timing', points: [
        'Be at the venue at the scheduled time. A team that does not show up for 30 minutes can lose the match.',
        'A match can be cancelled by the captain before it goes live.',
        'The captain ends the match - the side with more approved cuts wins.',
      ] },
      { icon: 'emoji_events', title: 'Tournaments', points: [
        "Only a registered team can play in a tournament. The captain's team gets registered from Menu > Tournaments.",
        'Tournament notices are sent as notifications - keep notifications ON.',
        "The tournament scorer's decision is final.",
      ] },
    ],
  },

  scoring: {
    title: 'Kite Scoring Rules',
    subtitle: 'How cuts become points',
    intro: "One approved kite cut = 1 point for the winner's team. Cuts are claimed in the app and confirmed by the other side.",
    sections: [
      { icon: 'content_cut', title: 'Claiming a cut', points: [
        'A player can claim only his own cut. The captain can claim a cut for any player of his team.',
        'Pick who won (your team) and who lost (opposing team), then send the claim.',
        'Pending claims do not change the score.',
      ] },
      { icon: 'verified', title: 'Approval', points: [
        'The opposing captain or the defeated player can approve or reject a claim.',
        "On approval the team gets +1 and both players' stats update (winner: cuts, loser: cuts lost, both: bouts).",
        'A rejected claim needs a short reason and gives no point.',
      ] },
      { icon: 'flag', title: 'Match formats: 5 / 7 / 9', points: [
        'The challenger chooses the format while sending the challenge: Open, First to 5, First to 7 or First to 9.',
        'In a 5 / 7 / 9 match, play continues until one side reaches that many approved cuts.',
        'When a side reaches the target both captains get a notification - the captain then ends the match to confirm the winner.',
        'In an Open match the captain ends the match whenever both sides agree; more cuts wins, equal cuts = tie.',
      ] },
      { icon: 'local_fire_department', title: 'Continue (streak) badges', points: [
        'A streak is cuts in a row by the same player without losing a bout.',
        'Streak of 5 / 7 / 9 earns the 5x / 7x / 9x badge in the player-wise score.',
        'A lost bout resets the streak to zero.',
      ] },
      { icon: 'leaderboard', title: 'Player-wise score', points: [
        "Menu > Score Center shows every player's cuts, cuts lost, bouts and best streak for each match.",
        'The running score timeline shows how the match moved cut by cut.',
      ] },
    ],
  },

  onboarding: {
    title: 'Getting Started',
    subtitle: 'Step-by-step onboarding guide',
    steps: [
      { emoji: '🪁', title: 'Welcome to Gulabi Charkhi', text: 'The kite battle arena of Jaipur. Challenge teams, claim cuts and climb the leaderboard.' },
      { emoji: '👥', title: 'Create or join a team', text: 'Open the Teams tab. Create your team (you become captain) or join one with an invite code.' },
      { emoji: '⚔️', title: 'Challenge a team', text: 'Captains open Battle Arena, pick an opponent, choose venue, time and format (Open / 5 / 7 / 9).' },
      { emoji: '✅', title: 'Accept and start', text: 'The opponent captain accepts. When both captains press Start Battle, the match goes LIVE.' },
      { emoji: '✂️', title: 'Claim every cut', text: 'Tap Claim Kite Cut, pick the winner and the loser. The other side approves it and the score updates.' },
      { emoji: '🏆', title: 'Tournaments & more', text: 'Use the menu icon on top for tournaments, messages, community, vlogs, streaming and insurance.' },
    ],
  },

  insurance: {
    title: 'Product Insurance',
    subtitle: 'Claim for damaged or lost products',
    coverTitle: 'What is covered',
    points: [
      'Products bought from the Gulabi Charkhi shop that arrive damaged or wrong',
      'Kites, charkhi / reels and thread lost or broken in transit',
      'Claim within 48 hours of delivery with a photo / video link as proof',
      'Our team reviews every claim and updates the status below',
    ],
  },
};

const ICONS = [
  'groups', 'health_and_safety', 'handshake', 'schedule', 'emoji_events', 'content_cut', 'verified',
  'flag', 'local_fire_department', 'leaderboard', 'gavel', 'info', 'warning', 'shield', 'star',
  'notifications', 'lock', 'sports', 'place', 'payments', 'rule', 'campaign',
];

module.exports = { DEFAULTS, ICONS };
