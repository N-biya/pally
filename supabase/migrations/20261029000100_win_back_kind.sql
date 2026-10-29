-- GROW-03: win-back messages get their own template kind. Added in its own
-- migration: a new enum value can't be used in the transaction that adds it.

alter type public.template_kind add value if not exists 'win_back';
