#define _POSIX_C_SOURCE 200809L

#include <gtk/gtk.h>
#include <time.h>
#include <stdio.h>
#include <stdint.h>
#include <inttypes.h>
#include <stdarg.h>

#include "cps_core.h"

#define DURATION 10.0

static CpsTest g_test;
static int g_rendered_done = 0;

static GtkWidget *w_zone;
static GtkWidget *w_big;
static GtkWidget *w_sub;
static GtkWidget *w_clicks_val;
static GtkWidget *w_cps_val;
static GtkWidget *w_best_val;

static double now_seconds(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return ts.tv_sec + ts.tv_nsec / 1e9;
}

static void set_bg(GtkWidget *w, const char *hex) {
    GtkCssProvider *p = g_object_get_data(G_OBJECT(w), "cps-bg-provider");
    char css[64];

    if (!p) {
        p = gtk_css_provider_new();
        gtk_style_context_add_provider(gtk_widget_get_style_context(w),
            GTK_STYLE_PROVIDER(p), GTK_STYLE_PROVIDER_PRIORITY_APPLICATION);
        g_object_set_data_full(G_OBJECT(w), "cps-bg-provider", p, g_object_unref);
    }

    snprintf(css, sizeof(css), "* { background-color: %s; }", hex);
    gtk_css_provider_load_from_data(p, css, -1, NULL);
}

static void markup(GtkWidget *lbl, const char *font, const char *fg,
                   const char *text) {
    char *m = g_markup_printf_escaped(
        "<span font='%s' foreground='%s'>%s</span>", font, fg, text);
    gtk_label_set_markup(GTK_LABEL(lbl), m);
    g_free(m);
}

static void markup_raw(GtkWidget *lbl, const char *fmt, ...) {
    char buf[256];
    va_list ap;
    va_start(ap, fmt);
    vsnprintf(buf, sizeof(buf), fmt, ap);
    va_end(ap);
    gtk_label_set_markup(GTK_LABEL(lbl), buf);
}

static void do_reset(void) {
    cps_reset(&g_test);
    g_rendered_done = 0;

    set_bg(w_zone, "#1a1a1a");
    markup(w_big, "monospace bold 28", "#f1f5f9", "Click to start");
    markup(w_sub, "monospace 13",      "#94a3b8", "10 second test");
    gtk_label_set_text(GTK_LABEL(w_clicks_val), "0");
    gtk_label_set_text(GTK_LABEL(w_cps_val),    "0.0");
}

static gboolean on_click(GtkWidget *w, GdkEventButton *ev, gpointer d) {
    (void)w; (void)ev; (void)d;
    int was_running = g_test.running;
    int was_done = g_test.done;

    cps_record_click(&g_test, now_seconds());
    if (g_test.running) {
        g_rendered_done = 0;
    }

    if (!was_running || was_done) {
        set_bg(w_zone, "#1e1230");
    }
    return TRUE;
}

static gboolean tick(gpointer d) {
    (void)d;
    if (!g_test.running && (!g_test.done || g_rendered_done)) {
        return G_SOURCE_CONTINUE;
    }

    double now     = now_seconds();
    cps_update(&g_test, now);
    double remain  = cps_remaining(&g_test, now);
    double cps     = cps_live_cps(&g_test, now);
    char   buf[64];

    snprintf(buf, sizeof(buf), "%" PRId64, g_test.clicks);
    gtk_label_set_text(GTK_LABEL(w_clicks_val), buf);
    snprintf(buf, sizeof(buf), "%.1f", cps);
    gtk_label_set_text(GTK_LABEL(w_cps_val), buf);

    if (g_test.running) {
        markup_raw(w_big,
            "<span font='monospace bold 28' foreground='#7c3aed'>%.1fs</span>", remain);
        markup_raw(w_sub,
            "<span font='monospace 13' foreground='#f1f5f9'>%" PRId64 " clicks  \xe2\x80\xa2  %.1f CPS</span>",
            g_test.clicks, cps);
    } else {
        g_rendered_done = 1;
        markup_raw(w_best_val,
            "<span font='monospace bold 20' foreground='#22c55e'>%.1f</span>",
            g_test.best_cps);
        set_bg(w_zone, "#0d1f0d");
        markup_raw(w_big,
            "<span font='monospace bold 28' foreground='#22c55e'>%.1f CPS</span>",
            g_test.final_cps);
        markup_raw(w_sub,
            "<span font='monospace 13' foreground='#f1f5f9'>%" PRId64 " clicks in %.0fs  \xe2\x80\xa2  click to retry</span>",
            g_test.clicks, g_test.duration);
    }
    return G_SOURCE_CONTINUE;
}

static GtkWidget *stat_block(GtkWidget *bar, const char *label, const char *init) {
    GtkWidget *box = gtk_box_new(GTK_ORIENTATION_VERTICAL, 2);
    GtkWidget *lbl = gtk_label_new(NULL);
    GtkWidget *val = gtk_label_new(NULL);

    markup(lbl, "monospace 9",      "#94a3b8", label);
    markup(val, "monospace bold 20","#f1f5f9", init);

    gtk_box_pack_start(GTK_BOX(box), lbl, FALSE, FALSE, 0);
    gtk_box_pack_start(GTK_BOX(box), val, FALSE, FALSE, 0);

    GtkWidget *eb = gtk_event_box_new();
    gtk_container_add(GTK_CONTAINER(eb), box);
    gtk_widget_set_margin_start(eb, 18); gtk_widget_set_margin_end(eb, 18);
    gtk_widget_set_margin_top(eb, 10);   gtk_widget_set_margin_bottom(eb, 10);
    set_bg(eb, "#1a1a1a");

    gtk_box_pack_start(GTK_BOX(bar), eb, TRUE, TRUE, 0);
    return val;
}

int main(int argc, char **argv) {
    gtk_init(&argc, &argv);
    cps_init(&g_test, DURATION);

    GtkWidget *win = gtk_window_new(GTK_WINDOW_TOPLEVEL);
    gtk_window_set_title(GTK_WINDOW(win), "CPS Test");
    gtk_window_set_resizable(GTK_WINDOW(win), FALSE);
    g_signal_connect(win, "destroy", G_CALLBACK(gtk_main_quit), NULL);
    set_bg(win, "#0f0f0f");

    GtkWidget *outer = gtk_box_new(GTK_ORIENTATION_VERTICAL, 0);
    gtk_widget_set_margin_start(outer, 24); gtk_widget_set_margin_end(outer, 24);
    gtk_widget_set_margin_top(outer, 24);   gtk_widget_set_margin_bottom(outer, 24);
    gtk_container_add(GTK_CONTAINER(win), outer);

    GtkWidget *title = gtk_label_new(NULL);
    markup(title, "monospace bold 13", "#94a3b8", "CPS TEST");
    gtk_widget_set_margin_bottom(title, 16);
    gtk_box_pack_start(GTK_BOX(outer), title, FALSE, FALSE, 0);

    w_zone = gtk_event_box_new();
    gtk_widget_set_size_request(w_zone, 500, 260);
    gtk_widget_add_events(w_zone, GDK_BUTTON_PRESS_MASK);
    g_signal_connect(w_zone, "button-press-event", G_CALLBACK(on_click), NULL);
    set_bg(w_zone, "#1a1a1a");

    GtkWidget *inner = gtk_box_new(GTK_ORIENTATION_VERTICAL, 8);
    gtk_widget_set_valign(inner, GTK_ALIGN_CENTER);
    gtk_widget_set_halign(inner, GTK_ALIGN_CENTER);
    gtk_container_add(GTK_CONTAINER(w_zone), inner);

    w_big = gtk_label_new(NULL);
    markup(w_big, "monospace bold 28", "#f1f5f9", "Click to start");
    gtk_box_pack_start(GTK_BOX(inner), w_big, FALSE, FALSE, 0);

    w_sub = gtk_label_new(NULL);
    markup(w_sub, "monospace 13", "#94a3b8", "10 second test");
    gtk_box_pack_start(GTK_BOX(inner), w_sub, FALSE, FALSE, 0);

    gtk_box_pack_start(GTK_BOX(outer), w_zone, FALSE, FALSE, 0);

    GtkWidget *bar = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 8);
    gtk_widget_set_margin_top(bar, 14);
    gtk_box_pack_start(GTK_BOX(outer), bar, FALSE, FALSE, 0);

    w_clicks_val = stat_block(bar, "CLICKS",   "0");
    w_cps_val    = stat_block(bar, "LIVE CPS", "0.0");
    w_best_val   = stat_block(bar, "BEST",     "\xe2\x80\x94");

    GtkWidget *btn = gtk_button_new_with_label("RESET");
    gtk_widget_set_margin_top(btn, 16);
    g_signal_connect_swapped(btn, "clicked", G_CALLBACK(do_reset), NULL);
    gtk_box_pack_start(GTK_BOX(outer), btn, FALSE, FALSE, 0);

    g_timeout_add(16, tick, NULL);
    gtk_widget_show_all(win);
    gtk_main();
    return 0;
}
