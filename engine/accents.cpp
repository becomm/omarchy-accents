// Omarchy Accents: accented characters for every app, as an fcitx5 module.
// Hold the accent key (the one chosen at install, e.g. Right Alt) and tap a letter:
// the first character of that letter's cycle shows as an underlined preview,
// each further tap moves to the next one, and letting go of the accent key
// types it. Shift gives capitals. Character tables are plain-text language
// files (see languages/fr.conf).

#include <fcitx-utils/key.h>
#include <fcitx-utils/keysym.h>
#include <fcitx-utils/textformatflags.h>
#include <fcitx-utils/trackableobject.h>
#include <fcitx-utils/utf8.h>
#include <fcitx/addonfactory.h>
#include <fcitx/addoninstance.h>
#include <fcitx/addonmanager.h>
#include <fcitx/event.h>
#include <fcitx/inputcontext.h>
#include <fcitx/inputpanel.h>
#include <fcitx/instance.h>
#include <fcitx/text.h>
#include <fcitx/userinterface.h>

#include <sys/stat.h>

#include <clocale>
#include <cstdlib>
#include <cwctype>
#include <fstream>
#include <memory>
#include <set>
#include <sstream>
#include <string>
#include <unordered_map>
#include <vector>

#ifndef OMARCHY_ACCENTS_DATADIR
#define OMARCHY_ACCENTS_DATADIR "/usr/share/omarchy-accents"
#endif

namespace {

using Cycle = std::vector<std::string>;

std::string trim(const std::string &s) {
    auto b = s.find_first_not_of(" \t\r");
    if (b == std::string::npos) return "";
    auto e = s.find_last_not_of(" \t\r");
    return s.substr(b, e - b + 1);
}

std::string home() {
    const char *h = std::getenv("HOME");
    return h ? h : "";
}

std::string configDir() {
    const char *x = std::getenv("XDG_CONFIG_HOME");
    std::string base = (x && *x) ? x : home() + "/.config";
    return base + "/omarchy-accents";
}

std::string dataHome() {
    const char *x = std::getenv("XDG_DATA_HOME");
    std::string base = (x && *x) ? x : home() + "/.local/share";
    return base + "/omarchy-accents";
}

long long mtimeOf(const std::string &path) {
    struct stat st;
    if (stat(path.c_str(), &st) != 0) return -1;
    return static_cast<long long>(st.st_mtim.tv_sec) * 1000000000LL + st.st_mtim.tv_nsec;
}

bool exists(const std::string &path) { return mtimeOf(path) >= 0; }

// Decodes \uXXXX and \s (space) so invisible characters stay readable in the files.
std::string unescape(const std::string &in) {
    std::string out;
    for (size_t i = 0; i < in.size(); ++i) {
        if (in[i] == '\\' && i + 1 < in.size()) {
            if (in[i + 1] == 's') { out += ' '; ++i; continue; }
            if (in[i + 1] == 'u' && i + 5 < in.size()) {
                uint32_t cp = std::strtoul(in.substr(i + 2, 4).c_str(), nullptr, 16);
                out += fcitx::utf8::UCS4ToUTF8(cp);
                i += 5;
                continue;
            }
        }
        out += in[i];
    }
    return out;
}

std::string upper(const std::string &s) {
    static locale_t loc = newlocale(LC_CTYPE_MASK, "C.UTF-8", (locale_t)0);
    std::string out;
    for (uint32_t cp : fcitx::utf8::MakeUTF8CharRange(s)) {
        uint32_t u = loc ? towupper_l(cp, loc) : cp;
        out += fcitx::utf8::UCS4ToUTF8(u);
    }
    return out;
}

} // namespace

class OmarchyAccents : public fcitx::AddonInstance {
public:
    explicit OmarchyAccents(fcitx::Instance *instance) : instance_(instance) {
        reload(true);
        handlers_.emplace_back(instance_->watchEvent(
            fcitx::EventType::InputContextKeyEvent, fcitx::EventWatcherPhase::PreInputMethod,
            [this](fcitx::Event &event) { onKey(static_cast<fcitx::KeyEvent &>(event)); }));
        for (auto type : {fcitx::EventType::InputContextFocusOut, fcitx::EventType::InputContextReset,
                          fcitx::EventType::InputContextSwitchInputMethod}) {
            handlers_.emplace_back(instance_->watchEvent(
                type, fcitx::EventWatcherPhase::PreInputMethod,
                [this](fcitx::Event &) { finish(); }));
        }
    }

    void reloadConfig() override { reload(true); }

private:
    // ---- configuration -------------------------------------------------
    void reload(bool force) {
        std::string cfg = configDir() + "/config";
        long long cfgTime = mtimeOf(cfg);
        std::string lang; // no language until the user picks one
        std::vector<std::string> triggers = {"ISO_Level3_Shift", "Alt_R"};
        enabled_ = true;
        if (cfgTime >= 0) {
            std::ifstream f(cfg);
            std::string line;
            while (std::getline(f, line)) {
                line = trim(line);
                if (line.empty() || line[0] == '#') continue;
                auto eq = line.find('=');
                if (eq == std::string::npos) continue;
                auto k = trim(line.substr(0, eq)), v = trim(line.substr(eq + 1));
                if (k == "language") lang = v;
                else if (k == "enabled") enabled_ = !(v == "false" || v == "0" || v == "no");
                else if (k == "trigger") {
                    triggers.clear();
                    std::istringstream ss(v);
                    for (std::string t; ss >> t;) triggers.push_back(t);
                }
            }
        }
        std::string langFile;
        if (!lang.empty() && lang.find('/') == std::string::npos)
        for (const auto &dir : {configDir() + "/languages", dataHome() + "/languages",
                                std::string(OMARCHY_ACCENTS_DATADIR) + "/languages"}) {
            if (exists(dir + "/" + lang + ".conf")) { langFile = dir + "/" + lang + ".conf"; break; }
        }
        long long langTime = langFile.empty() ? -1 : mtimeOf(langFile);
        if (!force && cfgTime == cfgTime_ && langFile == langFile_ && langTime == langTime_) return;
        cfgTime_ = cfgTime; langFile_ = langFile; langTime_ = langTime;

        triggers_.clear();
        for (const auto &t : triggers) {
            auto sym = fcitx::Key::keySymFromString(t);
            if (sym != FcitxKey_None) triggers_.insert(sym);
        }
        table_.clear();
        if (langFile.empty()) return;
        std::ifstream f(langFile);
        std::string line;
        std::unordered_map<fcitx::KeySym, Cycle> explicitUpper;
        while (std::getline(f, line)) {
            auto hash = line.find(" #");
            if (hash != std::string::npos) line = line.substr(0, hash);
            line = trim(line);
            if (line.empty() || line[0] == '#' || line[0] == '@') continue;
            auto eq = line.find('=');
            if (eq == std::string::npos) continue;
            auto keyName = trim(line.substr(0, eq));
            Cycle cycle;
            std::istringstream ss(line.substr(eq + 1));
            for (std::string item; ss >> item;) cycle.push_back(unescape(item));
            auto sym = fcitx::Key::keySymFromString(keyName);
            if (sym == FcitxKey_None || cycle.empty()) continue;
            table_[sym] = cycle;
            // A lowercase letter also gives its capitals with Shift, unless the file says otherwise.
            if (keyName.size() == 1 && keyName[0] >= 'a' && keyName[0] <= 'z') {
                auto up = fcitx::Key::keySymFromString(std::string(1, keyName[0] - 32));
                Cycle uc;
                for (auto &c : cycle) uc.push_back(upper(c));
                if (!table_.count(up)) table_[up] = uc;
            }
        }
    }

    // ---- key handling --------------------------------------------------
    void onKey(fcitx::KeyEvent &ke) {
        const fcitx::Key raw = ke.rawKey();
        fcitx::KeySym sym = raw.sym();
        auto *ic = ke.inputContext();
        // Some keyboards (virtual ones, remapped layouts) report a lowercase
        // letter with Shift held; treat it as the capital.
        if (raw.states().test(fcitx::KeyState::Shift) && sym >= FcitxKey_a && sym <= FcitxKey_z)
            sym = static_cast<fcitx::KeySym>(sym - (FcitxKey_a - FcitxKey_A));

        if (triggers_.count(sym)) {
            if (ke.isRelease()) {
                held_ = false;
                finish();
            } else {
                held_ = true;
                reload(false);
            }
            return; // the accent key itself reaches the app untouched
        }

        // Swallow the release of a key whose press became an accent.
        if (ke.isRelease()) {
            if (swallowed_.erase(raw.code())) ke.filterAndAccept();
            return;
        }
        if (raw.isModifier()) return;

        // Only while the accent key is down, and not combined with Ctrl/Super.
        auto states = raw.states();
        bool modDown = states.test(fcitx::KeyState::Mod5) || states.test(fcitx::KeyState::Alt);
        // The accent key was let go where we could not see it (another window,
        // a focus change): forget it, so a later Left Alt + letter stays a shortcut.
        if (held_ && !modDown) held_ = false;
        bool accentDown = held_ && modDown;
        if (!enabled_ || !accentDown || states.test(fcitx::KeyState::Ctrl) || states.test(fcitx::KeyState::Super)) {
            if (!held_) finish();
            return;
        }

        auto it = table_.find(sym);
        if (it == table_.end()) {
            finish();
            return;
        }
        ke.filterAndAccept();
        swallowed_.insert(raw.code());

        if (pendingIc_.get() == ic && pendingSym_ == sym) {
            index_ = (index_ + 1) % it->second.size();
        } else {
            finish();
            pendingIc_ = ic->watch();
            pendingSym_ = sym;
            index_ = 0;
        }
        show(ic, it->second[index_]);
    }

    bool usesPreedit(fcitx::InputContext *ic) const {
        return ic->capabilityFlags().test(fcitx::CapabilityFlag::Preedit);
    }

    // Shows the character the cycle is on. Nothing is typed until the accent
    // key is let go (see finish), so cycling never has to delete text: apps
    // that can preview show it underlined at the caret, and for the others
    // fcitx5 shows it in its own popup next to the caret.
    void show(fcitx::InputContext *ic, const std::string &text) {
        pendingText_ = text;
        fcitx::Text t;
        t.append(text, fcitx::TextFormatFlags{fcitx::TextFormatFlag::Underline});
        t.setCursor(text.size());
        if (usesPreedit(ic)) {
            ic->inputPanel().setClientPreedit(t);
            ic->updatePreedit();
        } else {
            ic->inputPanel().setPreedit(t);
            ic->updateUserInterface(fcitx::UserInterfaceComponent::InputPanel);
        }
    }

    // Takes the preview away and types the character it showed, if any.
    void finish() {
        auto *ic = pendingIc_.get();
        if (ic && !pendingText_.empty()) {
            if (usesPreedit(ic)) {
                ic->inputPanel().setClientPreedit(fcitx::Text());
                ic->updatePreedit();
            } else {
                ic->inputPanel().setPreedit(fcitx::Text());
                ic->updateUserInterface(fcitx::UserInterfaceComponent::InputPanel);
            }
            ic->commitString(pendingText_);
        }
        pendingIc_.unwatch();
        pendingText_.clear();
        pendingSym_ = FcitxKey_None;
    }

    fcitx::Instance *instance_;
    std::vector<std::unique_ptr<fcitx::HandlerTableEntry<fcitx::EventHandler>>> handlers_;
    std::unordered_map<fcitx::KeySym, Cycle> table_;
    std::set<fcitx::KeySym> triggers_;
    std::set<int> swallowed_;
    bool enabled_ = true;
    bool held_ = false;
    long long cfgTime_ = -2, langTime_ = -2;
    std::string langFile_;

    fcitx::TrackableObjectReference<fcitx::InputContext> pendingIc_;
    fcitx::KeySym pendingSym_ = FcitxKey_None;
    std::string pendingText_;
    size_t index_ = 0;
};

class OmarchyAccentsFactory : public fcitx::AddonFactory {
    fcitx::AddonInstance *create(fcitx::AddonManager *manager) override {
        return new OmarchyAccents(manager->instance());
    }
};

FCITX_ADDON_FACTORY(OmarchyAccentsFactory)
