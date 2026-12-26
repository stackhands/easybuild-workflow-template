The smoke checks of a stack run one at a time.
Two `eb-local dev` calls of `eb-local` 3.17.4 or older, started together where the RPATH wrappers of their build environment do not exist yet, can fail with `cannot write RPATH wrappers ... (Unsafe)`; a check then failed after a build that had succeeded.
