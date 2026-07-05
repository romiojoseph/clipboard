import { useState, useRef, useCallback, type ReactNode } from 'react';
import styles from './Tooltip.module.css';

type TooltipProps = {
    text: string;
    children: ReactNode;
};

export default function Tooltip({ text, children }: TooltipProps) {
    const [visible, setVisible] = useState(false);
    const [pos, setPos] = useState({ top: 0, left: 0 });
    const [dir, setDir] = useState<'above' | 'below'>('above');
    const wrapperRef = useRef<HTMLSpanElement>(null);
    const timerRef = useRef<ReturnType<typeof setTimeout>>(undefined);

    const show = useCallback(() => {
        clearTimeout(timerRef.current);
        timerRef.current = setTimeout(() => {
            if (!wrapperRef.current) return;
            const rect = wrapperRef.current.getBoundingClientRect();
            const gap = 6;
            const above = rect.top - gap;
            const below = window.innerHeight - rect.bottom - gap;
            if (above >= 40) {
                setPos({ top: rect.top - gap, left: rect.left + rect.width / 2 });
                setDir('above');
            } else {
                setPos({ top: rect.bottom + gap, left: rect.left + rect.width / 2 });
                setDir('below');
            }
            setVisible(true);
        }, 400);
    }, []);

    const hide = useCallback(() => {
        clearTimeout(timerRef.current);
        setVisible(false);
    }, []);

    return (
        <span
            ref={wrapperRef}
            className={styles.wrapper}
            onMouseEnter={show}
            onMouseLeave={hide}
        >
            {children}
            <span
                className={`${styles.tooltip} ${visible ? styles.visible : ''} ${dir === 'above' ? styles.above : styles.below}`}
                style={{ top: pos.top, left: pos.left }}
            >
                {text}
            </span>
        </span>
    );
}
