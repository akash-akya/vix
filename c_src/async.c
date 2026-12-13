#include <vips/vips.h>

#include "async.h"
#include "cleanup.h"
#include "utils.h"

/*
 * Streaming saves need dedicated threads: if all dirty IO schedulers wait
 * for readers, a reader that needs one to write a file can deadlock.
 *
 * Slots limit active work, not threads. A slow reader must not tie up a slot.
 */

#define MAX_ARGC 3

// Match the default number of BEAM dirty IO schedulers.
#define MAX_RUNNING_JOBS 10

typedef struct {
  ErlNifEnv *env;
  ErlNifPid caller;
  ERL_NIF_TERM reply_ref;

  VixNif nif;
  int argc;
  ERL_NIF_TERM argv[MAX_ARGC];

  GThread *thread;
} Job;

static GMutex lock;
static GCond slot_free;
static GCond no_jobs;
static GQueue pending = G_QUEUE_INIT;
static int slots = MAX_RUNNING_JOBS;
static int resuming; // workers waiting to reacquire a slot
static int jobs;     // live jobs, including pending ones

static ERL_NIF_TERM ATOM_VIX_RAISE;

// enif_send requires a NULL caller_env outside scheduler threads.
static void start_job(ErlNifEnv *caller_env, Job *job);

static Job *new_job(ErlNifEnv *env, VixNif nif, int argc,
                    const ERL_NIF_TERM argv[]) {
  Job *job = g_atomic_rc_box_new0(Job);

  job->env = enif_alloc_env();
  job->nif = nif;
  job->reply_ref = enif_make_copy(job->env, argv[0]);
  job->argc = argc - 1;
  for (int i = 0; i < job->argc; i++)
    job->argv[i] = enif_make_copy(job->env, argv[i + 1]);
  enif_self(env, &job->caller);
  return job;
}

static Job *job_ref(Job *job) {
  return g_atomic_rc_box_acquire(job);
}

// A worker can finish before vips_g_thread_new returns. The creator's
// reference prevents a premature join until job->thread is ready.
static void job_clear(gpointer data) {
  Job *job = data;

  if (job->thread)
    vix_cleanup_thread(job->thread);
  enif_free_env(job->env);

  g_mutex_lock(&lock);
  if (--jobs == 0)
    g_cond_broadcast(&no_jobs);
  g_mutex_unlock(&lock);
}

static void job_unref(Job *job) {
  g_atomic_rc_box_release_full(job, job_clear);
}

// Requires lock. Reserve slots for resuming workers so new jobs can't starve them.
static G_GNUC_WARN_UNUSED_RESULT Job *take_pending_job(void) {
  if (slots > resuming && !g_queue_is_empty(&pending)) {
    slots--;
    return g_queue_pop_head(&pending);
  }
  return NULL;
}

// Dropping the returned job would leak its reserved slot.
static G_GNUC_WARN_UNUSED_RESULT Job *release_slot(void) {
  Job *job;

  g_mutex_lock(&lock);
  slots++;
  g_cond_signal(&slot_free);
  job = take_pending_job();
  g_mutex_unlock(&lock);

  return job;
}

static void acquire_slot(void) {
  g_mutex_lock(&lock);
  resuming++;
  while (slots == 0)
    g_cond_wait(&slot_free, &lock);
  slots--;
  resuming--;
  g_mutex_unlock(&lock);
}

static void finish_job(ErlNifEnv *caller_env, Job *job, ERL_NIF_TERM result) {
  enif_send(caller_env, &job->caller, job->env,
            enif_make_tuple2(job->env, job->reply_ref, result));
  job_unref(job);
}

static gpointer run_job(gpointer data) {
  Job *job = data;
  ERL_NIF_TERM result, reason;

  result = job->nif(job->env, job->argc, job->argv);
  if (enif_has_pending_exception(job->env, &reason))
    result = enif_make_tuple2(job->env, ATOM_VIX_RAISE, reason);

  start_job(NULL, release_slot());
  finish_job(NULL, job, result);
  return NULL;
}

// Repeated thread creation failures must not grow the call stack.
static void start_job(ErlNifEnv *caller_env, Job *job) {
  while (job) {
    Job *next = NULL;
    job->thread = vips_g_thread_new("vix", run_job, job_ref(job));

    if (!job->thread) {
      vips_error_clear();
      // No worker will release its reference, so finish on its behalf.
      finish_job(caller_env, job,
                 make_error(job->env, "Failed to start a thread"));
      next = release_slot();
    }

    job_unref(job);
    job = next;
  }
}

void vix_async_wait(GCond *cond, GMutex *mutex) {
  start_job(NULL, release_slot());
  g_cond_wait(cond, mutex);

  // Let the reader proceed while we wait for a slot.
  g_mutex_unlock(mutex);
  acquire_slot();
  g_mutex_lock(mutex);
}

ERL_NIF_TERM vix_async(ErlNifEnv *env, VixNif nif, int argc,
                       const ERL_NIF_TERM argv[]) {
  Job *job;

  if (argc < 1 || argc > MAX_ARGC + 1)
    return enif_make_badarg(env);

  job = new_job(env, nif, argc, argv);

  g_mutex_lock(&lock);
  jobs++;
  g_queue_push_tail(&pending, job);
  job = take_pending_job();
  g_mutex_unlock(&lock);

  start_job(env, job);

  return ATOM_OK;
}

// Keep cleanup running until every worker's join has been queued.
void vix_async_stop(void) {
  g_mutex_lock(&lock);
  while (jobs > 0)
    g_cond_wait(&no_jobs, &lock);
  g_mutex_unlock(&lock);
}

int vix_async_init(ErlNifEnv *env) {
  ATOM_VIX_RAISE = make_atom(env, "vix_raise");
  return 0;
}
