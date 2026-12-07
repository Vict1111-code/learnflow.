import { readFileSync } from 'node:fs';
import { describe, expect, it } from 'vitest';

const migration = readFileSync(
  new URL('../../drizzle/migrations/0001_secure_shared_community_reads.sql', import.meta.url),
  'utf8',
);

describe('community sharing access rules', () => {
  it('shares posts with signed-in learners while keeping direct reads to authors', () => {
    expect(migration).toMatch(
      /CREATE POLICY "Authors view own community posts"[\s\S]*?ON public\.community_posts[\s\S]*?TO authenticated[\s\S]*?USING \(auth\.uid\(\) = user_id\)/,
    );
    expect(migration).toMatch(
      /CREATE OR REPLACE FUNCTION public\.get_shared_community_posts[\s\S]*?WHERE auth\.uid\(\) IS NOT NULL/,
    );
    expect(migration).toMatch(
      /REVOKE ALL ON FUNCTION public\.get_shared_community_posts\(text\) FROM PUBLIC, anon/,
    );
    expect(migration).toMatch(
      /GRANT EXECUTE ON FUNCTION public\.get_shared_community_posts\(text\) TO authenticated, service_role/,
    );
  });

  it('shares comments with signed-in learners while keeping direct reads to authors', () => {
    expect(migration).toMatch(
      /CREATE POLICY "Authors view own comments"[\s\S]*?ON public\.post_comments[\s\S]*?TO authenticated[\s\S]*?USING \(auth\.uid\(\) = user_id\)/,
    );
    expect(migration).toMatch(
      /CREATE OR REPLACE FUNCTION public\.get_shared_post_comments[\s\S]*?WHERE auth\.uid\(\) IS NOT NULL/,
    );
    expect(migration).toMatch(
      /GRANT EXECUTE ON FUNCTION public\.get_shared_post_comments\(uuid\) TO authenticated, service_role/,
    );
  });

  it('keeps group discovery while exposing invite codes only to owners', () => {
    expect(migration).toMatch(
      /CREATE POLICY "Owners view raw study groups"[\s\S]*?ON public\.study_groups[\s\S]*?TO authenticated[\s\S]*?USING \(auth\.uid\(\) = owner_id\)/,
    );
    expect(migration).toMatch(
      /CASE WHEN groups\.owner_id = auth\.uid\(\) THEN groups\.invite_code ELSE NULL END/,
    );
    expect(migration).toMatch(
      /CREATE OR REPLACE FUNCTION public\.join_study_group_by_invite[\s\S]*?caller_id uuid := auth\.uid\(\)/,
    );
  });
});