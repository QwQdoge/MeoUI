import QtQuick
import MeoUI

Item {
    id: control

    property url source
    property Component sourceComponent
    // URL pages can receive their required construction properties before
    // Component.onCompleted runs. This keeps deep links from briefly rendering
    // with defaults.
    property var sourceProperties: ({})
    property var componentProperties: ({})
    // A changing key can intentionally reload the same URL with different
    // properties, such as two KCM routes sharing one page component.
    property string pageKey: ""
    property int direction: 1
    property real transitionDistance: 32 * MeoTheme.globalScale
    // URL-backed pages are compiled and instantiated across frames so route
    // changes do not monopolize the GUI thread. Component-backed routes keep
    // their normal synchronous construction semantics in Qt.
    property bool asynchronous: true
    // A URL-loaded page is usually a lightweight Item with no implicit size.
    // The host owns the viewport, so make every loaded page fill it instead of
    // requiring each page root to repeat anchors.fill: parent.
    property bool fillLoadedItem: true
    // A host that knows the target page geometry can provide a detailed
    // skeleton. Without one, MeoLoadingFeedback falls back to the compact M3E
    // indicator after its anti-flash delay.
    property Component loadingPlaceholder: null
    // Always honor an anti-flash delay (default MeoTheme.loadingFeedbackDelay)
    // even when a skeleton placeholder is provided, so fast or cached route
    // switches never strobe the skeleton before revealing the page.
    property int loadingDelay: MeoTheme.loadingFeedbackDelay
    // A page that has finished constructing must never be held behind a
    // cosmetic minimum display time. Callers can opt into a longer hold for a
    // special transition, but the latency-safe default reveals content on the
    // same turn that Loader reports it ready.
    property int loadingMinimumVisibleDuration: 0
    property string loadingAccessibleName: qsTr("Loading page")
    // Bounded LRU cache for URL-backed pages keyed by pageKey. Revisiting a
    // cached route skips QML compilation/instantiation and animates immediately
    // while keeping memory strictly bounded.
    property bool cachePages: true
    property int maxCachedPages: 6
    readonly property int cachedPageCount: _cacheOrder.length
    readonly property var currentItem: _activeLoader ? _activeLoader.item : null
    // Route identity follows the page that has completed its visual handoff.
    // readyPageKey identifies the most recently constructed page and is useful
    // to hosts that need to acknowledge an asynchronous load before the
    // transition settles.
    readonly property string currentPageKey: committedPageKey
    readonly property string readyPageKey: loadedPageKey
    readonly property bool transitioning: pageTransition.running
    readonly property bool loading: requestInFlight
    readonly property bool loadingFeedbackVisible: loadingFeedback.feedbackVisible
    readonly property int enterDuration: MeoTheme.motionDurationPageEnter
    readonly property int exitDuration: MeoTheme.motionDurationPageExit

    signal pageLoaded(Item item)

    property bool initialized: false
    property bool componentReady: false
    property bool requestQueued: false
    property bool transitionRequestPending: false
    property bool requestInFlight: false
    property int requestSerial: 0
    property int pendingDirection: 1
    property int transitionDirection: 1
    property string pendingPageKey: ""
    property string committedPageKey: ""
    property string loadedPageKey: ""
    property var pendingComponentProperties: ({})
    property var _activeLoader: null
    property var incomingLoader: null
    property var outgoingLoader: null
    property var _cacheByKey: ({})
    property var _cacheOrder: []

    clip: true

    Item {
        id: emptyAnimationTarget
        visible: false
    }

    Component {
        id: slotLoaderComponent

        Loader {
            id: slotLoader
            property int requestId: 0
            property string cacheKey: ""
            property string sourceSignature: ""
            property bool isCached: false
            asynchronous: control.asynchronous
            anchors.top: parent ? parent.top : undefined
            anchors.bottom: parent ? parent.bottom : undefined
            width: parent ? parent.width : 0
            opacity: 0
            visible: opacity > 0
            enabled: false
            onWidthChanged: control.sizeLoadedItem(slotLoader)
            onHeightChanged: control.sizeLoadedItem(slotLoader)
            onLoaded: {
                control.sizeLoadedItem(slotLoader)
                const loadedRequestId = slotLoader.requestId
                if (slotLoader === control.incomingLoader)
                    Qt.callLater(function() { control.beginTransition(slotLoader, loadedRequestId) })
            }
            onStatusChanged: {
                if (status === Loader.Error && slotLoader === control.incomingLoader)
                    control.requestInFlight = false
            }
        }
    }

    function applyProperties(item, properties) {
        if (!item || !properties)
            return
        for (const propertyName in properties) {
            if (item[propertyName] !== properties[propertyName])
                item[propertyName] = properties[propertyName]
        }
    }

    function sizeLoadedItem(loader) {
        if (!fillLoadedItem || !loader || !loader.item)
            return
        loader.item.x = 0
        loader.item.y = 0
        loader.item.width = loader.width
        loader.item.height = loader.height
    }

    function parkLoader(loader) {
        if (!loader)
            return
        loader.opacity = 0
        loader.x = 0
        loader.scale = 1
        loader.enabled = false
    }

    function disposeLoader(loader) {
        if (!loader)
            return
        loader.sourceComponent = null
        loader.source = ""
        parkLoader(loader)
        loader.destroy()
    }

    function touchCacheKey(key) {
        if (!key)
            return
        const nextOrder = []
        for (let i = 0; i < _cacheOrder.length; ++i) {
            if (_cacheOrder[i] !== key)
                nextOrder.push(_cacheOrder[i])
        }
        nextOrder.push(key)
        _cacheOrder = nextOrder
    }

    function removeCacheEntry(key, destroyEntry) {
        const entry = _cacheByKey[key]
        if (entry) {
            delete _cacheByKey[key]
            if (destroyEntry)
                disposeLoader(entry)
        }
        const nextOrder = []
        for (let i = 0; i < _cacheOrder.length; ++i) {
            if (_cacheOrder[i] !== key)
                nextOrder.push(_cacheOrder[i])
        }
        _cacheOrder = nextOrder
    }

    function evictCacheIfNeeded() {
        const limit = cachePages ? Math.max(0, maxCachedPages) : 0
        while (_cacheOrder.length > limit) {
            let evicted = false
            for (let i = 0; i < _cacheOrder.length; ++i) {
                const candidateKey = _cacheOrder[i]
                const candidate = _cacheByKey[candidateKey]
                if (candidate === _activeLoader || candidate === incomingLoader || candidate === outgoingLoader)
                    continue
                removeCacheEntry(candidateKey, true)
                evicted = true
                break
            }
            if (!evicted)
                break
        }
    }

    function clearCache() {
        const keys = _cacheOrder.slice(0)
        for (let i = 0; i < keys.length; ++i) {
            const key = keys[i]
            const entry = _cacheByKey[key]
            if (entry === _activeLoader || entry === incomingLoader || entry === outgoingLoader) {
                if (entry)
                    entry.isCached = false
                removeCacheEntry(key, false)
            } else {
                removeCacheEntry(key, true)
            }
        }
    }

    function releaseOutgoingLoader(loader) {
        if (!loader || loader === _activeLoader)
            return
        if (loader.isCached && cachePages && maxCachedPages > 0 && loader.cacheKey !== "") {
            parkLoader(loader)
            evictCacheIfNeeded()
        } else {
            if (loader.cacheKey !== "" && _cacheByKey[loader.cacheKey] === loader)
                removeCacheEntry(loader.cacheKey, false)
            disposeLoader(loader)
        }
    }

    function schedulePageRequest() {
        if (!componentReady || requestQueued)
            return
        requestQueued = true
        Qt.callLater(function() {
            requestQueued = false
            requestPage()
        })
    }

    function showPage(nextSource, properties, nextDirection, key) {
        sourceProperties = properties || ({})
        direction = nextDirection === undefined ? 1 : nextDirection
        sourceComponent = null
        source = nextSource
        pageKey = key === undefined ? String(nextSource) : key
        schedulePageRequest()
    }

    function showComponent(nextComponent, properties, nextDirection, key) {
        componentProperties = properties || ({})
        direction = nextDirection === undefined ? 1 : nextDirection
        source = ""
        sourceComponent = nextComponent
        pageKey = key === undefined ? "" : key
        schedulePageRequest()
    }

    function requestPage() {
        const hasUrl = source && String(source).length > 0
        // A QML Component property can be represented as either null or
        // undefined while it is cleared. Treat only a real component as a
        // component route; otherwise URL pages would silently never load.
        const hasComponent = !!sourceComponent
        if (!hasUrl && !hasComponent)
            return

        // A new destination must never complete the active animation by
        // jumping it to its final frame. Keep the current handoff continuous,
        // coalesce repeated navigation to the latest public source/key, and
        // load that destination as soon as the handoff is complete.
        if (pageTransition.running) {
            transitionRequestPending = true
            return
        }

        // If a previous async load was still in flight and superseded before
        // completing, clean up the abandoned loader so it never leaks.
        if (requestInFlight && incomingLoader && incomingLoader !== _activeLoader) {
            if (!incomingLoader.isCached)
                disposeLoader(incomingLoader)
            else if (incomingLoader.status !== Loader.Ready)
                removeCacheEntry(incomingLoader.cacheKey, true)
            incomingLoader = null
        }

        transitionRequestPending = false
        requestSerial += 1
        pendingDirection = direction < 0 ? -1 : 1
        pendingPageKey = pageKey
        pendingComponentProperties = componentProperties || ({})

        const signature = hasUrl ? String(source) : ""
        const canCache = cachePages && maxCachedPages > 0 && hasUrl && pageKey !== ""
        const cachedLoader = canCache ? _cacheByKey[pageKey] : null

        if (cachedLoader
                && cachedLoader.sourceSignature === signature
                && cachedLoader.status === Loader.Ready
                && cachedLoader.item !== null) {
            touchCacheKey(pageKey)
            applyProperties(cachedLoader.item, sourceProperties)
            sizeLoadedItem(cachedLoader)
            if (cachedLoader === _activeLoader && initialized) {
                requestInFlight = false
                loadedPageKey = pendingPageKey
                committedPageKey = pendingPageKey
                pageLoaded(cachedLoader.item)
                return
            }
            requestInFlight = false
            incomingLoader = cachedLoader
            outgoingLoader = _activeLoader
            incomingLoader.requestId = requestSerial
            beginTransition(incomingLoader, requestSerial)
            return
        }

        if (cachedLoader && cachedLoader !== _activeLoader)
            removeCacheEntry(pageKey, true)

        requestInFlight = true
        const nextLoader = slotLoaderComponent.createObject(control, {
            "requestId": requestSerial,
            "cacheKey": canCache ? pageKey : "",
            "sourceSignature": signature,
            "isCached": canCache
        })
        if (canCache) {
            _cacheByKey[pageKey] = nextLoader
            touchCacheKey(pageKey)
        }
        incomingLoader = nextLoader
        outgoingLoader = _activeLoader
        if (hasComponent) {
            incomingLoader.source = ""
            incomingLoader.sourceComponent = sourceComponent
        } else {
            incomingLoader.sourceComponent = null
            incomingLoader.setSource(source, sourceProperties)
        }
    }

    function beginTransition(loader, loadedRequestId) {
        if (loader !== incomingLoader || loadedRequestId !== requestSerial)
            return
        requestInFlight = false
        sizeLoadedItem(loader)
        if (loader.sourceComponent)
            applyProperties(loader.item, pendingComponentProperties)
        loadedPageKey = pendingPageKey
        pageLoaded(loader.item)
        if (!initialized || !outgoingLoader || outgoingLoader === incomingLoader) {
            _activeLoader = incomingLoader
            initialized = true
            committedPageKey = pendingPageKey
            loader.opacity = 1
            loader.x = 0
            loader.scale = 1
            loader.enabled = true
            evictCacheIfNeeded()
            if (transitionRequestPending)
                schedulePageRequest()
            return
        }

        if (MeoTheme.reduceMotion) {
            const previousLoader = outgoingLoader
            incomingLoader.opacity = 1
            incomingLoader.x = 0
            incomingLoader.scale = 1
            _activeLoader = incomingLoader
            committedPageKey = pendingPageKey
            incomingLoader.enabled = true
            outgoingLoader = null
            releaseOutgoingLoader(previousLoader)
            if (transitionRequestPending)
                schedulePageRequest()
            return
        }

        transitionDirection = pendingDirection
        incomingLoader.opacity = 0
        incomingLoader.x = transitionDistance * transitionDirection
        incomingLoader.scale = 0.992
        incomingLoader.enabled = true
        outgoingLoader.opacity = 1
        outgoingLoader.x = 0
        outgoingLoader.scale = 1
        outgoingLoader.enabled = false
        pageTransition.restart()
    }

    // Coalesce property notifications. A `showPage()` call updates source,
    // properties, and key together; loading once on the next event-loop turn
    // prevents those notifications from successively replacing and clearing
    // loaders.
    onSourceChanged: schedulePageRequest()
    onSourceComponentChanged: schedulePageRequest()
    onPageKeyChanged: schedulePageRequest()
    onCachePagesChanged: {
        if (!cachePages)
            clearCache()
    }
    onMaxCachedPagesChanged: evictCacheIfNeeded()
    Component.onCompleted: {
        componentReady = true
        schedulePageRequest()
    }
    Component.onDestruction: {
        const seen = []
        for (const key in _cacheByKey) {
            const entry = _cacheByKey[key]
            if (entry && seen.indexOf(entry) === -1) {
                seen.push(entry)
                disposeLoader(entry)
            }
        }
        if (_activeLoader && seen.indexOf(_activeLoader) === -1)
            disposeLoader(_activeLoader)
        if (incomingLoader && seen.indexOf(incomingLoader) === -1)
            disposeLoader(incomingLoader)
        if (outgoingLoader && seen.indexOf(outgoingLoader) === -1)
            disposeLoader(outgoingLoader)
    }

    MeoLoadingFeedback {
        id: loadingFeedback
        objectName: "meoPageHostLoadingFeedback"
        anchors.fill: parent
        z: 100
        active: control.requestInFlight
        delay: control.loadingDelay
        minimumVisibleDuration: control.loadingMinimumVisibleDuration
        placeholder: control.loadingPlaceholder
        accessibleName: control.loadingAccessibleName
    }

    ParallelAnimation {
        id: pageTransition

        NumberAnimation {
            target: control.incomingLoader || emptyAnimationTarget
            property: "opacity"
            to: 1
            duration: control.enterDuration
            easing.type: Easing.BezierSpline; easing.bezierCurve: MeoTheme.motionEasingEmphasizedDecelerate
        }
        NumberAnimation {
            target: control.incomingLoader || emptyAnimationTarget
            property: "x"
            to: 0
            duration: control.enterDuration
            easing.type: Easing.BezierSpline; easing.bezierCurve: MeoTheme.motionEasingEmphasizedDecelerate
        }
        NumberAnimation {
            target: control.incomingLoader || emptyAnimationTarget
            property: "scale"
            to: 1
            duration: control.enterDuration
            easing.type: Easing.BezierSpline; easing.bezierCurve: MeoTheme.motionEasingEmphasizedDecelerate
        }
        NumberAnimation {
            target: control.outgoingLoader || emptyAnimationTarget
            property: "opacity"
            to: 0
            duration: control.exitDuration
            easing.type: Easing.BezierSpline; easing.bezierCurve: MeoTheme.motionEasingStandardAccelerate
        }
        NumberAnimation {
            target: control.outgoingLoader || emptyAnimationTarget
            property: "x"
            to: -control.transitionDistance * 0.35 * control.transitionDirection
            duration: control.exitDuration
            easing.type: Easing.BezierSpline; easing.bezierCurve: MeoTheme.motionEasingStandardAccelerate
        }

        onFinished: {
            const previousLoader = control.outgoingLoader
            control._activeLoader = control.incomingLoader
            control.committedPageKey = control.pendingPageKey
            if (control.incomingLoader)
                control.incomingLoader.enabled = true
            control.outgoingLoader = null
            control.releaseOutgoingLoader(previousLoader)
            if (control.transitionRequestPending)
                control.schedulePageRequest()
        }
    }
}
