import { useState, useEffect, useRef } from 'react';
import { X as XIcon } from '@phosphor-icons/react';
import Tooltip from './Tooltip';
import styles from './SearchBar.module.css';

type SearchBarProps = {
    query: string;
    onQueryChange: (value: string) => void;
};

export default function SearchBar({ query, onQueryChange }: SearchBarProps) {
    const [local, setLocal] = useState(query);
    const timer = useRef<ReturnType<typeof setTimeout>>(undefined);

    useEffect(() => {
        setLocal(query);
    }, [query]);

    const handleChange = (value: string) => {
        setLocal(value);
        clearTimeout(timer.current);
        timer.current = setTimeout(() => onQueryChange(value), 250);
    };

    const clear = () => {
        setLocal('');
        clearTimeout(timer.current);
        onQueryChange('');
    };

    return (
        <div className={styles.searchContainer}>
            <Tooltip text="Search clips by content">
            <input
                type="text"
                value={local}
                placeholder="Search clips..."
                className={styles.input}
                onChange={(event) => handleChange(event.target.value)}
            />
            </Tooltip>
            {local && (
                <Tooltip text="Clear search">
                <button
                    type="button"
                    className={styles.clearBtn}
                    onClick={clear}
                    tabIndex={-1}
                >
                    <XIcon size={14} weight="bold" />
                </button>
                </Tooltip>
            )}
        </div>
    );
}
